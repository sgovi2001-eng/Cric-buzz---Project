"""Guided SQL exercises and a separate custom query editor."""
import sqlite3
import streamlit as st
from utils.db_connection import read_only_query
from utils.queries import load_queries
from utils.ui import page_intro

page_intro("SQL practice", "Pick an exercise, run it and explore the results.", "LEARNING SPACE")
queries = load_queries()
mode = st.radio("Choose a mode", ["Guided exercises", "Custom query"], horizontal=True)
if mode == "Guided exercises":
    level = st.selectbox("Difficulty", ["Beginner", "Intermediate", "Advanced", "All exercises"])
    numbers = {"Beginner": range(1, 9), "Intermediate": range(9, 17),
               "Advanced": range(17, 26), "All exercises": range(1, 26)}[level]
    number = st.selectbox("Exercise", list(numbers), format_func=lambda n: f"Q{n:02d} · {queries[n][0]}")
    title, sql = queries[number]
    with st.expander("View SQL solution"):
        st.code(sql, language="sql")
    query_key = f"exercise:{number}"
else:
    sql = st.text_area("SQL query", "SELECT * FROM match_context LIMIT 10", height=170)
    st.caption("Read-only queries only. Results are limited to 1,000 rows.")
    query_key = "custom:" + sql

if st.button("Run query", type="primary", icon="▶️"):
    try:
        result, truncated = read_only_query(sql)
        st.session_state["query_result"] = (query_key, result, truncated)
    except (sqlite3.Error, ValueError) as exc:
        st.session_state.pop("query_result", None)
        st.error(f"Could not run the query: {exc}")

saved = st.session_state.get("query_result")
if saved and saved[0] == query_key:
    _, result, truncated = saved
    st.subheader("Results")
    st.caption(f"{len(result):,} rows shown" + (" · first 1,000 rows" if truncated else ""))
    st.dataframe(result, hide_index=True, width="stretch")
    st.download_button("Download CSV", result.to_csv(index=False).encode("utf-8"),
                       file_name="query_results.csv", mime="text/csv")
else:
    st.caption("Select Run query to see the results.")

