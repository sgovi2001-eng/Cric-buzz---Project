"""Interactive Cricbuzz match centre."""
import pandas as pd
import streamlit as st
from utils.cricbuzz import ApiError, get_key, matches_from_payload, request_json, scorecard_tables
from utils.ui import (interactive_bars, match_tile, page_intro, podium, scoreboard,
                      section_heading)

page_intro("Live matches", "Explore scores, innings and player performances.", "Match centre")
key = get_key()
if not key:
    st.info("Add RAPIDAPI_KEY to .streamlit/secrets.toml to view Cricbuzz matches.")
    st.stop()

control, refresh, settings = st.columns([3, 1, 1], vertical_alignment="bottom")
with control:
    status = st.segmented_control("Match status", ["Live", "Recent", "Upcoming"],
                                  default="Live", label_visibility="collapsed") or "Live"
with refresh:
    refresh_now = st.button("Refresh", icon="🔄", width="stretch")
with settings:
    with st.popover("Settings", icon="⚙️", width="stretch"):
        auto = st.toggle("Auto-refresh every 60 seconds", value=False)


@st.cache_data(ttl=30, show_spinner=False)
def fetch(path, api_key):
    """Cache provider calls briefly to reduce API usage."""
    return request_json(path, api_key)


if refresh_now:
    fetch.clear()


def team_info(info, number):
    """Return a team's display name and short label."""
    team = info.get(f"team{number}", {}) or {}
    name = str(team.get("teamName") or team.get("teamname") or f"Team {number}")
    short = str(team.get("teamSName") or team.get("teamsname") or "".join(w[0] for w in name.split() if w))
    return name, short


def match_label(match):
    """Return readable team names for a match."""
    info = match.get("matchInfo", {})
    return team_info(info, 1)[0], team_info(info, 2)[0]


def score_for(match, cards, number):
    """Prefer the latest scorecard innings, then the match-list score."""
    info = match.get("matchInfo", {})
    name, short = team_info(info, number)
    matching = [c for c in cards if str(c["team"]).casefold() in (name.casefold(), short.casefold())]
    if matching:
        values = matching[-1]["score"]
        runs, wickets, overs = values.get("score"), values.get("wickets"), values.get("overs")
    else:
        values = (match.get("matchScore", {}) or {}).get(f"team{number}Score", {}) or {}
        innings = [v for v in values.values() if isinstance(v, dict)]
        latest = innings[-1] if innings else {}
        runs, wickets, overs = latest.get("runs"), latest.get("wickets"), latest.get("overs")
    score = "Yet to bat" if runs is None else f"{runs}/{wickets}" if wickets is not None else str(runs)
    detail = f"{overs} overs" if overs is not None else "Score unavailable" if runs is None else ""
    return name, short, score, detail


def normalized_table(rows, kind):
    """Normalize gateway fields into readable scorecard columns."""
    data = pd.DataFrame(rows)
    if data.empty:
        return data
    aliases = {
        "Player": ["name", "batName", "bowlName", "nickname"],
        "Runs": ["runs"], "Balls": ["balls"], "4s": ["fours"], "6s": ["sixes"],
        "Strike rate": ["strkrate", "strikeRate", "strikerate"],
        "Dismissal": ["outdec", "outDesc", "dismissal"],
        "Overs": ["overs"], "Maidens": ["maidens"], "Wickets": ["wickets"],
        "Economy": ["economy", "econ"],
    }
    columns = (["Player", "Runs", "Balls", "4s", "6s", "Strike rate", "Dismissal"]
               if kind == "batting" else ["Player", "Overs", "Maidens", "Runs", "Wickets", "Economy"])
    output = {}
    for label in columns:
        field = next((key for key in aliases[label] if key in data.columns), None)
        if field:
            output[label] = data[field]
    result = pd.DataFrame(output)
    for col in ("Runs", "Balls", "4s", "6s", "Strike rate", "Maidens", "Wickets", "Economy"):
        if col in result:
            result[col] = pd.to_numeric(result[col], errors="coerce")
    return result


def show_innings(cards, match_id):
    """Show selectable innings, interactive charts and detailed tables."""
    if not cards:
        st.info("A detailed scorecard is not available yet.")
        return
    section_heading("Innings explorer")
    selected = st.selectbox("Choose innings", range(len(cards)),
                            format_func=lambda n: f"Innings {n+1} · {cards[n]['team']}",
                            key=f"innings_{match_id}")
    card = cards[selected]
    batting, bowling, full = st.tabs(["🏏 Batting", "🎯 Bowling", "📋 Full scorecard"])
    bat = normalized_table(card["batting"], "batting")
    bowl = normalized_table(card["bowling"], "bowling")
    with batting:
        if "Player" in bat and "Runs" in bat and not bat["Runs"].dropna().empty:
            leaders = bat.dropna(subset=["Runs"]).sort_values("Runs", ascending=False)
            podium([(r.Player, f"{r.Runs:g}") for r in leaders.head(3).itertuples()], "Runs")
            st.caption("Hover over a bar to inspect a batter's runs.")
            values = leaders.head(8)[["Player", "Runs"]].to_dict("records")
            interactive_bars(values, "Player", "Runs", height=max(160, len(values)*29))
        else:
            st.caption("Batting figures are not available yet.")
    with bowling:
        if "Player" in bowl and "Wickets" in bowl and not bowl["Wickets"].dropna().empty:
            leaders = bowl.dropna(subset=["Wickets"]).sort_values("Wickets", ascending=False)
            st.caption("Wickets by bowler · hover for details")
            values = leaders.head(8)[["Player", "Wickets"]].to_dict("records")
            interactive_bars(values, "Player", "Wickets", color="#a65c31",
                             height=max(160, len(values)*29))
        else:
            st.caption("Bowling figures are not available yet.")
    with full:
        st.markdown("**Batting**")
        st.dataframe(bat, hide_index=True, width="stretch",
                     column_config={"Runs": st.column_config.NumberColumn(format="%d"),
                                    "Strike rate": st.column_config.NumberColumn(format="%.2f")})
        st.markdown("**Bowling**")
        st.dataframe(bowl, hide_index=True, width="stretch",
                     column_config={"Economy": st.column_config.NumberColumn(format="%.2f")})


def select_match(state_key, match_id):
    st.session_state[state_key] = match_id


def move_page(state_key, direction, maximum):
    st.session_state[state_key] = max(0, min(maximum, st.session_state.get(state_key, 0) + direction))


@st.fragment(run_every=60 if auto and status == "Live" else None)
def show_live():
    try:
        matches = matches_from_payload(fetch(f"/matches/v1/{status.lower()}", key))
    except ApiError as exc:
        st.error(str(exc))
        return
    if not matches:
        st.info(f"No {status.lower()} matches are available right now.")
        return
    ids = [str(m["matchInfo"]["matchId"]) for m in matches]
    selected_key, page_key = f"selected_{status}", f"match_page_{status}"
    if st.session_state.get(selected_key) not in ids:
        st.session_state[selected_key] = ids[0]
    page_count = (len(matches) + 2) // 3
    page = min(st.session_state.get(page_key, 0), page_count - 1)
    header, back, forward = st.columns([5, 1, 1], vertical_alignment="center")
    with header:
        section_heading(f"Match centre · {len(matches)} matches")
    with back:
        st.button("‹", key=f"prev_{status}", help="Previous matches", disabled=page == 0,
                  on_click=move_page, args=(page_key, -1, page_count-1), width="stretch")
    with forward:
        st.button("›", key=f"next_{status}", help="Next matches", disabled=page >= page_count-1,
                  on_click=move_page, args=(page_key, 1, page_count-1), width="stretch")
    for col, match in zip(st.columns(3), matches[page*3:page*3+3]):
        with col:
            info = match["matchInfo"]
            mid = str(info["matchId"])
            a, b = match_label(match)
            active = st.session_state[selected_key] == mid
            match_tile(a, b, str(info.get("matchFormat") or info.get("matchDesc") or status),
                       str(info.get("status") or info.get("matchDesc") or ""), active)
            st.button("Viewing match" if active else "View match", key=f"choose_{status}_{mid}",
                      type="primary" if active else "secondary", width="stretch",
                      on_click=select_match, args=(selected_key, mid))
    chosen = matches[ids.index(st.session_state[selected_key])]
    info = chosen["matchInfo"]
    cards, card_error = [], None
    try:
        payload = fetch(f"/mcenter/v1/{int(info['matchId'])}/scard", key)
        cards = scorecard_tables(payload)
    except (ApiError, ValueError, KeyError) as exc:
        card_error = str(exc)
    venue = info.get("venueInfo", {}) or {}
    place = " · ".join(str(venue[k]) for k in ("ground", "city") if venue.get(k)) or "Not provided"
    scoreboard(str(info.get("seriesName") or "Cricbuzz match"),
               str(info.get("status") or "Status unavailable"), place,
               [score_for(chosen, cards, 1), score_for(chosen, cards, 2)], live=status == "Live")
    if card_error:
        st.warning(card_error)
    show_innings(cards, info["matchId"])


show_live()

