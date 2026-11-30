import os
import numpy as np
import pandas as pd
import psycopg2
import streamlit as st
from urllib.parse import urlparse

st.set_page_config(page_title='CharacterConnect', page_icon='🎭', layout='wide')

@st.cache_data(ttl=60)
def load_data():
    conn = psycopg2.connect(host=os.getenv('POSTGRES_HOST','character_job_postgres'), port=os.getenv('POSTGRES_PORT','5432'), dbname=os.environ['POSTGRES_DB'], user=os.environ['POSTGRES_USER'], password=os.environ['POSTGRES_PASSWORD'], connect_timeout=10)
    conn.set_session(readonly=True, isolation_level='REPEATABLE READ')
    try:
        def query(sql):
            with conn.cursor() as cur:
                cur.execute(sql)
                return pd.DataFrame(cur.fetchall(), columns=[d.name for d in cur.description])
        matches = query('SELECT * FROM production.v_latest_matches')
        profiles = query('''SELECT character_code, trait_name, character_score FROM silver.int_character_work_styles_centered''')
        weights = query('SELECT onet_code, trait_name, job_score FROM silver.stg_occupation_scores')
        jobs = query('''SELECT source_posting_id, job_url, skills, experience_level, work_arrangement, location FROM silver.stg_job_postings''')
        count = query('SELECT COUNT(*) AS n FROM bronze.raw_job_postings').iloc[0,0]
        return matches, profiles, weights, jobs, count
    finally:
        conn.close()

st.title('CharacterConnect')
st.caption('Explore fictional personalities, occupational work styles and real job advertisements.')
try:
    matches, profiles, weights, jobs, raw_count = load_data()
except Exception:
    st.error('Could not load the warehouse. Check the PostgreSQL connection and completed dbt models.')
    st.stop()
if matches.empty or profiles.empty:
    st.warning('No published matches. Run the data pipeline first.')
    st.stop()
matches['compatibility_score'] = matches['compatibility_score'].astype(float)
profiles['character_score'] = profiles['character_score'].astype(float)
weights['job_score'] = weights['job_score'].astype(float)
people = matches[['character_code','character_name','movie_title']].drop_duplicates().set_index('character_code')
postings = matches[['onet_code','occupation_title','source_posting_id','posting_title','company','salary','salary_currency','city']].drop_duplicates().merge(jobs,on='source_posting_id',how='left',validate='one_to_one').set_index('onet_code')
P = profiles.pivot(index='character_code',columns='trait_name',values='character_score').reindex(people.index)
W = weights.pivot(index='onet_code',columns='trait_name',values='job_score').reindex(index=postings.index,columns=P.columns)
if P.isna().any().any() or W.isna().any().any() or (W.abs().sum(axis=1)==0).any():
    st.error('Incomplete character or occupation profiles. Check the pipeline quality tests.')
    st.stop()
std = P.std(ddof=1)

def skills_of(value):
    return [str(x) for x in value if isinstance(x,str) and x.strip()] if isinstance(value,list) else []

def text_or(value, fallback='Not provided'):
    return str(value) if pd.notna(value) and str(value).strip() else fallback

def show_job(code):
    j = postings.loc[code]
    st.subheader(j.posting_title)
    st.write(text_or(j.company), '·', text_or(j.location if pd.notna(j.location) else j.city))
    salary = f'{j.salary:,.0f} {text_or(j.salary_currency, "")} / year' if pd.notna(j.salary) else 'Not provided'
    st.write('Annual salary:', salary)
    st.write('Experience:', text_or(j.experience_level), '· Work arrangement:', text_or(j.work_arrangement))
    st.write('Advertised skills:', ', '.join(skills_of(j.skills)) or 'Not provided')
    url = j.job_url
    if isinstance(url,str) and urlparse(url).scheme == 'https' and urlparse(url).hostname in ('www.linkedin.com','linkedin.com'):
        st.link_button('View original LinkedIn advertisement',url)
    st.caption('Advertisement from the warehouse snapshot; current vacancy status is not verified.')

def label(code):
    p = people.loc[code]
    return f'{p.character_name} — {text_or(p.movie_title, "Unknown universe")}'

cols=st.columns(4)
for col, title, val in zip(cols,['Characters','Available occupations','Ingested advertisements','Latest snapshot'],[len(people),len(postings),raw_count,str(matches.snapshot_date.max())]):
    col.metric(title,val)
st.info('Educational career exploration only. Scores are relative model outputs, not probabilities, qualifications or hiring recommendations.')
t1,t2,t3=st.tabs(['Find my match','Explore characters','Explore occupations'])
with t1:
    st.header('Build your profile')
    levels={'Very low':-2,'Low':-1,'Average':0,'High':1,'Very high':2,'Not answered':None}
    all_skills=sorted({s for v in postings.skills for s in skills_of(v)},key=str.casefold)
    with st.form('profile'):
        st.caption('Rate yourself relative to an average person. Unanswered work styles are excluded from matching.')
        cols=st.columns(3)
        ratings={}
        for i,trait in enumerate(P.columns):
            ratings[trait]=cols[i%3].selectbox(trait,list(levels),index=5,key='rating_'+trait)
        selected_skills=st.multiselect('Technical skills you have',all_skills)
        submitted=st.form_submit_button('Find my matches',type='primary')
    if submitted:
        st.session_state['profile_answers']=(ratings,selected_skills)
    if 'profile_answers' in st.session_state:
        ratings,selected_skills=st.session_state['profile_answers']
        answered=[t for t,v in ratings.items() if levels[v] is not None]
        if len(answered)<3:
            st.warning('Answer at least three work styles to calculate a match.')
        else:
            u=pd.Series({t:levels[ratings[t]]*std[t] for t in answered})
            w=W[answered]
            scores=w.mul(u).sum(axis=1)/w.abs().sum(axis=1).replace(0,np.nan)
            distances=np.sqrt(P[answered].sub(u).pow(2).mean(axis=1))
            ranking=postings[['occupation_title','posting_title','company']].copy()
            ranking['Personality score']=scores
            chosen={s.casefold() for s in selected_skills}
            ranking['Skill overlap (%)']=[100*len(chosen & {s.casefold() for s in skills_of(v)})/len({s.casefold() for s in skills_of(v)}) if skills_of(v) and chosen else np.nan for v in postings.skills]
            ranking=ranking.sort_values('Personality score',ascending=False).dropna(subset=['Personality score'])
            if ranking.empty:
                st.warning('No occupation has nonzero work-style weights for the selected traits.')
            else:
                st.subheader('Your closest fictional character')
                st.write(label(distances.idxmin()))
                st.caption(f'Profile distance: {distances.min():.6f} (smaller is closer)')
                st.subheader('Occupation ranking')
                st.dataframe(ranking.reset_index(drop=True),hide_index=True,use_container_width=True,column_config={'Personality score':st.column_config.NumberColumn(format='%.6f'),'Skill overlap (%)':st.column_config.NumberColumn(format='%.1f')})
                st.caption('Personality ranking uses answered traits only. Skill overlap is exact, case-insensitive coverage of advertised skills, not a qualification assessment.')
                code=st.selectbox('Explore a recommended job',ranking.index.tolist(),format_func=lambda x:postings.loc[x,'occupation_title'])
                if ranking.loc[code,'Personality score']<=0:
                    st.warning('This relative compatibility score is nonpositive; a high rank does not imply a strong fit.')
                show_job(code)
                candidates=matches[(matches.onet_code==code)&(matches.compatibility_score>0)].copy()
                candidates['Profile distance']=candidates.character_code.map(distances)
                candidates=candidates.sort_values(['Profile distance','compatibility_score'],ascending=[True,False])
                st.subheader('Similar characters with positive occupation alignment')
                if candidates.empty:
                    st.write('No positively aligned character found for this occupation.')
                else:
                    st.dataframe(candidates[['character_name','movie_title','Profile distance','compatibility_score']].head(5),hide_index=True,use_container_width=True)
with t2:
    st.header('Explore fictional characters')
    code=st.selectbox('Character',sorted(people.index,key=label),format_func=label)
    rows=matches[matches.character_code==code].sort_values('compatibility_score',ascending=False)
    st.dataframe(rows[['occupation_title','posting_title','company','compatibility_score']],hide_index=True,use_container_width=True)
    st.bar_chart(rows.set_index('occupation_title')['compatibility_score'])
    job=st.selectbox('View job advertisement',rows.onet_code.tolist(),format_func=lambda x:postings.loc[x,'occupation_title'],key='character_job')
    show_job(job)
with t3:
    st.header('Explore occupations')
    job=st.selectbox('Occupation',postings.index.tolist(),format_func=lambda x:postings.loc[x,'occupation_title'],key='occupation_job')
    show_job(job)
    st.subheader('Top 10 fictional characters')
    rows=matches[matches.onet_code==job].sort_values('compatibility_score',ascending=False).head(10)
    st.dataframe(rows[['character_name','movie_title','compatibility_score']],hide_index=True,use_container_width=True)
    st.caption('Positive scores indicate above-baseline alignment under the exploratory model.')
