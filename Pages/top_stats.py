"""Interactive Cricbuzz player leaderboards."""
import pandas as pd
import streamlit as st
from utils.cricbuzz import ApiError, get_key, record_rows, request_json
from utils.ui import interactive_bars, page_intro, podium, section_heading

page_intro("Player stats", "Compare leading players across cricket formats.", "Leaderboard")
key = get_key()
if not key:
    st.info("Add RAPIDAPI_KEY to .streamlit/secrets.toml to view Cricbuzz records.")
    st.stop()

left, right = st.columns([2, 1], vertical_alignment="bottom")
with left:
    fmt = st.segmented_control("Format", ["Test", "ODI", "T20"], default="ODI") or "ODI"
with right:
    metric = st.selectbox("Leaderboard", ["Most runs", "Highest score", "Most wickets", "Best economy"])


@st.cache_data(ttl=120, show_spinner=False)
def fetch_records(stat, format_id, api_key):
    """Cache leaderboard responses briefly."""
    return request_json("/stats/v1/topstats/0", api_key,
                        {"statsType": stat, "matchType": format_id})


types = {"Most runs": "mostRuns", "Highest score": "highestScore",
         "Most wickets": "mostWickets", "Best economy": "lowestEcon"}
try:
    payload = fetch_records(types[metric], {"Test": "1", "ODI": "2", "T20": "3"}[fmt], key)
    rows = record_rows(payload)
except ApiError as exc:
    st.error(str(exc))
    st.stop()
if not rows:
    st.info("No records are available for this selection.")
    st.stop()

raw = pd.DataFrame(rows)
preferred = {"Most runs": ["r", "runs"], "Highest score": ["hs", "highest score"],
             "Most wickets": ["w", "wkts", "wickets"],
             "Best economy": ["econ", "economy", "eco"]}[metric]
value_col = next((c for c in raw.columns if c.strip().lower() in preferred), raw.columns[-1])
data = pd.DataFrame({"Player": raw[raw.columns[0]].astype(str),
                     "Value": pd.to_numeric(raw[value_col].astype(str).str.replace("*", "", regex=False),
                                            errors="coerce")}).dropna(subset=["Value"])
if data.empty:
    st.info("No numeric figures are available for this selection.")
    st.stop()

section_heading(f"{metric} · {fmt}")
podium([(r.Player, f"{r.Value:,.2f}".rstrip("0").rstrip("."))
        for r in data.head(3).itertuples()], metric)
section_heading("Top 10 comparison")
st.caption("Hover over a bar to see the player and figure.")
interactive_bars(data.head(10).to_dict("records"), "Player", "Value", height=320)
with st.expander("View leaderboard table"):
    ranking = data.head(10).copy()
    ranking.insert(0, "Rank", range(1, len(ranking) + 1))
    st.dataframe(ranking.rename(columns={"Value": metric}), hide_index=True, width="stretch")

