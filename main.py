"""Entry point for Cricbuzz LiveStats."""
import streamlit as st
from utils.cricbuzz import get_key
from utils.db_connection import initialize
from utils.ui import apply_style, sidebar_brand, show_flash

st.set_page_config(page_title="Cricbuzz LiveStats", page_icon="🏏",
                   layout="wide", initial_sidebar_state="expanded")
apply_style()
initialize()
navigation = st.navigation([
    st.Page("pages/home.py", title="Home", icon="🏠", default=True),
    st.Page("pages/live_matches.py", title="Live matches", icon="📡"),
    st.Page("pages/top_stats.py", title="Player stats", icon="📊"),
    st.Page("pages/sql_queries.py", title="SQL practice", icon="🔎"),
    st.Page("pages/crud_operations.py", title="Manage data", icon="🛠️"),
], position="hidden")
sidebar_brand()
with st.sidebar:
    for path, title, icon in [
        ("pages/home.py", "Home", "🏠"),
        ("pages/live_matches.py", "Live matches", "📡"),
        ("pages/top_stats.py", "Player stats", "📊"),
    ]:
        st.page_link(path, label=title, icon=icon)
    with st.expander("Advanced Tools", expanded=navigation.title in ("SQL practice", "Manage data")):
        st.page_link("pages/sql_queries.py", label="SQL practice", icon="🔎")
        st.page_link("pages/crud_operations.py", label="Manage data", icon="🛠️")
    st.divider()
    st.caption("API key configured" if get_key() else "API key required for live scores")
show_flash()
navigation.run()

