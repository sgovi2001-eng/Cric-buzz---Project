"""Focused forms for maintaining the practice database."""
import sqlite3
import streamlit as st
from utils.crud import ROLES, delete_player, delete_stat, save_player, save_stat
from utils.db_connection import frame
from utils.ui import flash, page_intro

page_intro("Manage data", "Add, edit or remove records in the practice database.", "DATABASE TOOLS")
section = st.radio("Record type", ["Players", "Match statistics"], horizontal=True)
action = st.radio("What would you like to do?", ["Add", "Edit", "Delete"], horizontal=True)
teams = frame("SELECT id,name FROM teams ORDER BY name")
team_names = dict(zip(teams.id, teams.name))


def report_error(exc):
    """Explain database constraints in plain language."""
    if isinstance(exc, sqlite3.IntegrityError):
        st.error("This record is duplicated or linked to other records. Check the details and try again.")
    else:
        st.error(str(exc))


if section == "Players":
    players = frame("SELECT p.*,t.name AS team FROM players p JOIN teams t ON t.id=p.team_id ORDER BY p.name")
    selected = None
    if action != "Add":
        if players.empty:
            st.info("There are no players to select yet.")
            st.stop()
        search = st.text_input("Search players", placeholder="Enter a player or team name")
        filtered = players[players["name"].str.contains(search, case=False, regex=False) |
                           players["team"].str.contains(search, case=False, regex=False)]
        if filtered.empty:
            st.info("No players match your search.")
            st.stop()
        pid = st.selectbox("Select a player", filtered.id.tolist(), format_func=lambda x:
                           f"{filtered.loc[filtered.id == x, 'name'].iloc[0]} · "
                           f"{filtered.loc[filtered.id == x, 'team'].iloc[0]}")
        selected = filtered.loc[filtered.id == pid].iloc[0]
    if action == "Delete":
        st.warning("Players with linked match records cannot be deleted.")
        with st.form("delete_player"):
            confirm = st.checkbox("I confirm this player should be deleted")
            submitted = st.form_submit_button("Delete player")
        if submitted and confirm:
            try:
                delete_player(int(selected.id))
                flash("Player deleted.")
                st.rerun()
            except (sqlite3.Error, ValueError) as exc:
                report_error(exc)
    else:
        with st.form("player_form"):
            st.subheader("Player details")
            name = st.text_input("Full name", value=str(selected["name"]) if selected is not None else "",
                                 placeholder="e.g. Alex Morgan")
            a, b = st.columns(2)
            team_ids = list(team_names)
            team = a.selectbox("Team", team_ids, format_func=team_names.get,
                               index=team_ids.index(selected.team_id) if selected is not None else 0)
            role = b.selectbox("Role", ROLES, index=ROLES.index(selected.role) if selected is not None else 0)
            batting = a.text_input("Batting style", value=str(selected.batting_style) if selected is not None else "Right-hand")
            bowling = b.text_input("Bowling style", value=str(selected.bowling_style) if selected is not None else "None")
            submitted = st.form_submit_button("Save player", type="primary")
        if submitted:
            try:
                save_player(name, int(team), role, batting, bowling,
                            int(selected.id) if selected is not None else None)
                flash("Player saved.")
                st.rerun()
            except (sqlite3.Error, ValueError) as exc:
                report_error(exc)
    with st.expander("Browse all players"):
        st.dataframe(players[["name", "team", "role", "batting_style", "bowling_style"]],
                     hide_index=True, width="stretch")
else:
    kind = st.radio("Statistics type", ["batting", "bowling"], horizontal=True)
    matches = frame("SELECT id,description,match_date FROM match_context ORDER BY match_date DESC,id DESC")
    if matches.empty:
        st.info("There are no matches available.")
        st.stop()
    search = st.text_input("Find a match", placeholder="Search by team or date")
    matches = matches[matches.description.str.contains(search, case=False, regex=False) |
                      matches.match_date.str.contains(search, case=False, regex=False)]
    if matches.empty:
        st.info("No matches found.")
        st.stop()
    match_id = st.selectbox("Match", matches.id.tolist(), format_func=lambda x:
        f"{matches.loc[matches.id == x, 'match_date'].iloc[0]} · {matches.loc[matches.id == x, 'description'].iloc[0]}")
    innings = frame("SELECT i.id,i.innings_no,i.batting_team_id,t.name AS team FROM innings i "
                    "JOIN teams t ON t.id=i.batting_team_id WHERE i.match_id=? ORDER BY i.innings_no", (int(match_id),))
    if innings.empty:
        st.info("This match has no innings yet.")
        st.stop()
    iid = st.selectbox("Innings", innings.id.tolist(), format_func=lambda x:
        f"Innings {innings.loc[innings.id == x, 'innings_no'].iloc[0]} · {innings.loc[innings.id == x, 'team'].iloc[0]}")
    records = frame(f"SELECT s.*,p.name FROM {kind} s JOIN players p ON p.id=s.player_id WHERE s.innings_id=?", (int(iid),))
    if action == "Add":
        batting_team = int(innings.loc[innings.id == iid, "batting_team_id"].iloc[0])
        if kind == "batting":
            eligible = frame("SELECT id,name FROM players WHERE team_id=? ORDER BY name", (batting_team,))
        else:
            eligible = frame("SELECT p.id,p.name FROM players p JOIN matches m ON m.id=? "
                             "WHERE p.team_id IN (m.team1_id,m.team2_id) AND p.team_id<>? ORDER BY p.name",
                             (int(match_id), batting_team))
        eligible = eligible[~eligible.id.isin(records.player_id)]
        if eligible.empty:
            st.info("All eligible players already have a record for this innings.")
            st.stop()
        pid = st.selectbox("Player", eligible.id.tolist(), format_func=lambda x:
                           eligible.loc[eligible.id == x, "name"].iloc[0])
        existing = None
    else:
        if records.empty:
            st.info("There are no records to edit or delete in this innings.")
            st.stop()
        pid = st.selectbox("Player", records.player_id.tolist(), format_func=lambda x:
                           records.loc[records.player_id == x, "name"].iloc[0])
        existing = records.loc[records.player_id == pid].iloc[0]
    if action == "Delete":
        with st.form("delete_stat"):
            confirm = st.checkbox("Confirm deletion of this record and any linked partnerships")
            submitted = st.form_submit_button("Delete statistic")
        if submitted and confirm:
            try:
                delete_stat(kind, int(iid), int(pid))
                flash("Statistic deleted.")
                st.rerun()
            except (sqlite3.Error, ValueError) as exc:
                report_error(exc)
    else:
        def initial(field, default=0):
            return int(existing[field]) if existing is not None else default

        with st.form("stat_form"):
            st.subheader(f"{kind.title()} details")
            a, b = st.columns(2)
            if kind == "batting":
                position = a.number_input("Batting position", 1, 11, initial("position", 1))
                runs = b.number_input("Runs", 0, 1000, initial("runs"))
                balls = a.number_input("Balls faced", 0, 2000, initial("balls"))
                dismissed = b.checkbox("Dismissed", value=bool(initial("dismissed")))
                values = (int(position), int(runs), int(balls), int(dismissed))
            else:
                balls = a.number_input("Legal balls bowled", 0, 2000, initial("balls"))
                runs = b.number_input("Runs conceded", 0, 2000, initial("runs"))
                wickets = a.number_input("Wickets", 0, 10, initial("wickets"))
                values = (int(balls), int(runs), int(wickets))
            submitted = st.form_submit_button("Save statistic", type="primary")
        if submitted:
            try:
                save_stat(kind, int(iid), int(pid), values, int(pid) if existing is not None else None)
                flash("Statistic saved.")
                st.rerun()
            except (sqlite3.Error, ValueError) as exc:
                report_error(exc)
    with st.expander("Browse innings records"):
        st.dataframe(records.drop(columns=["innings_id", "player_id"], errors="ignore"),
                     hide_index=True, width="stretch")

