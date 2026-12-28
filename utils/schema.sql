PRAGMA foreign_keys = ON;
CREATE TABLE IF NOT EXISTS teams (
    id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, country TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS venues (
    id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, city TEXT NOT NULL,
    country TEXT NOT NULL, capacity INTEGER NOT NULL CHECK(capacity > 0)
);
CREATE TABLE IF NOT EXISTS series (
    id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE, host_country TEXT NOT NULL,
    format TEXT NOT NULL CHECK(format IN ('Test','ODI','T20')),
    start_date TEXT NOT NULL, planned_matches INTEGER NOT NULL CHECK(planned_matches > 0)
);
CREATE TABLE IF NOT EXISTS players (
    id INTEGER PRIMARY KEY, name TEXT NOT NULL UNIQUE,
    team_id INTEGER NOT NULL REFERENCES teams(id),
    role TEXT NOT NULL CHECK(role IN ('Batsman','Bowler','All-rounder','Wicket-keeper')),
    batting_style TEXT NOT NULL, bowling_style TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS matches (
    id INTEGER PRIMARY KEY, description TEXT NOT NULL, match_date TEXT NOT NULL,
    series_id INTEGER NOT NULL REFERENCES series(id), venue_id INTEGER NOT NULL REFERENCES venues(id),
    team1_id INTEGER NOT NULL REFERENCES teams(id), team2_id INTEGER NOT NULL REFERENCES teams(id),
    winner_id INTEGER REFERENCES teams(id), toss_winner_id INTEGER REFERENCES teams(id),
    toss_decision TEXT CHECK(toss_decision IN ('bat','bowl')),
    first_batting_id INTEGER NOT NULL REFERENCES teams(id),
    margin INTEGER CHECK(margin >= 0), margin_type TEXT CHECK(margin_type IN ('runs','wickets','innings')),
    status TEXT NOT NULL CHECK(status IN ('Completed','No result')),
    CHECK(team1_id <> team2_id),
    CHECK(winner_id IS NULL OR winner_id IN (team1_id,team2_id)),
    CHECK(toss_winner_id IS NULL OR toss_winner_id IN (team1_id,team2_id)),
    CHECK(first_batting_id IN (team1_id,team2_id))
);
CREATE TABLE IF NOT EXISTS innings (
    id INTEGER PRIMARY KEY, match_id INTEGER NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
    innings_no INTEGER NOT NULL CHECK(innings_no > 0), batting_team_id INTEGER NOT NULL REFERENCES teams(id),
    UNIQUE(match_id, innings_no)
);
CREATE TABLE IF NOT EXISTS batting (
    innings_id INTEGER NOT NULL REFERENCES innings(id) ON DELETE CASCADE,
    player_id INTEGER NOT NULL REFERENCES players(id), position INTEGER NOT NULL CHECK(position BETWEEN 1 AND 11),
    runs INTEGER NOT NULL CHECK(runs >= 0), balls INTEGER NOT NULL CHECK(balls >= 0),
    dismissed INTEGER NOT NULL CHECK(dismissed IN (0,1)),
    PRIMARY KEY(innings_id, player_id), UNIQUE(innings_id, position)
);
CREATE TABLE IF NOT EXISTS bowling (
    innings_id INTEGER NOT NULL REFERENCES innings(id) ON DELETE CASCADE,
    player_id INTEGER NOT NULL REFERENCES players(id), balls INTEGER NOT NULL CHECK(balls >= 0),
    runs INTEGER NOT NULL CHECK(runs >= 0), wickets INTEGER NOT NULL CHECK(wickets BETWEEN 0 AND 10),
    PRIMARY KEY(innings_id, player_id)
);
CREATE TABLE IF NOT EXISTS fielding (
    match_id INTEGER NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
    player_id INTEGER NOT NULL REFERENCES players(id), catches INTEGER NOT NULL CHECK(catches >= 0),
    stumpings INTEGER NOT NULL CHECK(stumpings >= 0), run_outs INTEGER NOT NULL CHECK(run_outs >= 0),
    PRIMARY KEY(match_id, player_id)
);
CREATE TABLE IF NOT EXISTS partnerships (
    innings_id INTEGER NOT NULL REFERENCES innings(id) ON DELETE CASCADE,
    player1_id INTEGER NOT NULL REFERENCES players(id), player2_id INTEGER NOT NULL REFERENCES players(id),
    runs INTEGER NOT NULL CHECK(runs >= 0), CHECK(player1_id <> player2_id),
    PRIMARY KEY(innings_id, player1_id, player2_id)
);
CREATE INDEX IF NOT EXISTS idx_matches_date ON matches(match_date);
CREATE INDEX IF NOT EXISTS idx_matches_venue ON matches(venue_id);
CREATE INDEX IF NOT EXISTS idx_innings_match ON innings(match_id);
CREATE INDEX IF NOT EXISTS idx_batting_player ON batting(player_id);
CREATE INDEX IF NOT EXISTS idx_bowling_player ON bowling(player_id);
CREATE INDEX IF NOT EXISTS idx_players_team ON players(team_id);
CREATE VIEW IF NOT EXISTS match_context AS
SELECT m.*, s.format, s.name AS series_name, v.name AS venue_name,
       v.city, v.country AS venue_country, a.name AS team1, b.name AS team2,
       w.name AS winner, t.name AS toss_winner, f.name AS first_batting
FROM matches m JOIN series s ON s.id=m.series_id
JOIN venues v ON v.id=m.venue_id JOIN teams a ON a.id=m.team1_id
JOIN teams b ON b.id=m.team2_id LEFT JOIN teams w ON w.id=m.winner_id
LEFT JOIN teams t ON t.id=m.toss_winner_id JOIN teams f ON f.id=m.first_batting_id;
CREATE VIEW IF NOT EXISTS batting_matches AS
SELECT i.match_id, b.player_id, SUM(b.runs) AS runs, SUM(b.balls) AS balls,
       SUM(b.dismissed) AS dismissals
FROM batting b JOIN innings i ON i.id=b.innings_id GROUP BY i.match_id,b.player_id;
CREATE VIEW IF NOT EXISTS bowling_matches AS
SELECT i.match_id, b.player_id, SUM(b.balls) AS balls, SUM(b.runs) AS runs,
       SUM(b.wickets) AS wickets
FROM bowling b JOIN innings i ON i.id=b.innings_id GROUP BY i.match_id,b.player_id;
CREATE VIEW IF NOT EXISTS player_format_stats AS
WITH bat AS (
 SELECT b.player_id,m.format, COUNT(*) AS batting_innings, SUM(b.runs) AS runs,
        SUM(b.balls) AS balls, SUM(b.dismissed) AS dismissals,
        SUM(CASE WHEN b.runs>=100 THEN 1 ELSE 0 END) AS centuries
 FROM batting b JOIN innings i ON i.id=b.innings_id
 JOIN match_context m ON m.id=i.match_id WHERE m.status='Completed'
 GROUP BY b.player_id,m.format
), bowl AS (
 SELECT b.player_id,m.format,SUM(b.balls) AS balls,SUM(b.runs) AS runs,SUM(b.wickets) AS wickets
 FROM bowling b JOIN innings i ON i.id=b.innings_id
 JOIN match_context m ON m.id=i.match_id WHERE m.status='Completed'
 GROUP BY b.player_id,m.format
), field AS (
 SELECT f.player_id,m.format,COUNT(*) AS matches,SUM(f.catches) AS catches,
        SUM(f.stumpings) AS stumpings,SUM(f.run_outs) AS run_outs
 FROM fielding f JOIN match_context m ON m.id=f.match_id WHERE m.status='Completed'
 GROUP BY f.player_id,m.format
), appearances AS (
 SELECT b.player_id,i.match_id FROM batting b JOIN innings i ON i.id=b.innings_id
 UNION SELECT b.player_id,i.match_id FROM bowling b JOIN innings i ON i.id=b.innings_id
 UNION SELECT player_id,match_id FROM fielding
), participation AS (
 SELECT a.player_id,m.format,COUNT(*) AS matches FROM appearances a
 JOIN match_context m ON m.id=a.match_id WHERE m.status='Completed'
 GROUP BY a.player_id,m.format
), keys AS (
 SELECT player_id,format FROM bat UNION SELECT player_id,format FROM bowl
 UNION SELECT player_id,format FROM field
)
SELECT k.player_id,k.format,COALESCE(z.matches,0) AS matches,
 COALESCE(b.batting_innings,0) AS batting_innings,COALESCE(b.runs,0) AS runs,
 COALESCE(b.balls,0) AS batting_balls,COALESCE(b.dismissals,0) AS dismissals,
 1.0*b.runs/NULLIF(b.dismissals,0) AS batting_average,
 100.0*b.runs/NULLIF(b.balls,0) AS strike_rate,COALESCE(b.centuries,0) AS centuries,
 COALESCE(w.wickets,0) AS wickets,COALESCE(w.balls,0) AS bowling_balls,
 COALESCE(w.runs,0) AS conceded,1.0*w.runs/NULLIF(w.wickets,0) AS bowling_average,
 6.0*w.runs/NULLIF(w.balls,0) AS economy,
 COALESCE(f.catches,0) AS catches,COALESCE(f.stumpings,0) AS stumpings,
 COALESCE(f.run_outs,0) AS run_outs
FROM keys k LEFT JOIN bat b ON b.player_id=k.player_id AND b.format=k.format
LEFT JOIN bowl w ON w.player_id=k.player_id AND w.format=k.format
LEFT JOIN participation z ON z.player_id=k.player_id AND z.format=k.format
LEFT JOIN field f ON f.player_id=k.player_id AND f.format=k.format;

