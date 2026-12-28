"""Welcome page for the Cricbuzz dashboard."""
import streamlit as st
from utils.cricbuzz import get_key
from utils.ui import home_hero, section_heading

home_hero()
section_heading("Explore cricket")
cards = [
    ("home-live-card", "Live matches", "pages/live_matches.py", "📡"),
    ("home-player-card", "Player stats", "pages/top_stats.py", "📊"),
]
for col, (card_key, title, path, icon) in zip(st.columns(2, gap="medium"), cards):
    with col, st.container(key=card_key):
        st.page_link(path, label=title, icon=icon, width="stretch")

st.caption("Open Advanced Tools in the sidebar for SQL practice and data management.")
if not get_key():
    st.info("Configure RAPIDAPI_KEY in .streamlit/secrets.toml to enable Cricbuzz scores.")

