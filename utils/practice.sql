-- Q01 | India players
SELECT p.name, p.role, p.batting_style, p.bowling_style
FROM players p JOIN teams ON teams.id=p.team_id
WHERE teams.name='India' ORDER BY p.name;

-- Q02 | Matches in the latest seven days of the dataset
SELECT description, team1, team2, venue_name, city, match_date
FROM match_context
WHERE match_date >= date((SELECT MAX(match_date) FROM matches), '-6 days')
ORDER BY match_date DESC, id DESC;

-- Q03 | Top ODI run scorers
SELECT p.name, s.runs, ROUND(s.batting_average,2) AS batting_average, s.centuries
FROM player_format_stats s JOIN players p ON p.id=s.player_id
WHERE s.format='ODI' AND s.runs>0 ORDER BY s.runs DESC, p.name LIMIT 10;

-- Q04 | Large venues
SELECT name, city, country, capacity FROM venues
WHERE capacity>25000 ORDER BY capacity DESC, name LIMIT 10;

-- Q05 | Team wins
SELECT t.name, COUNT(m.id) AS wins FROM teams t
LEFT JOIN matches m ON m.winner_id=t.id AND m.status='Completed'
GROUP BY t.id, t.name ORDER BY wins DESC, t.name;

-- Q06 | Players by role
SELECT role, COUNT(*) AS players FROM players GROUP BY role ORDER BY players DESC, role;

-- Q07 | Highest individual innings by format
SELECT m.format, MAX(b.runs) AS highest_score FROM batting b
JOIN innings i ON i.id=b.innings_id JOIN match_context m ON m.id=i.match_id
WHERE m.status='Completed' GROUP BY m.format ORDER BY m.format;

-- Q08 | Series starting in 2024
SELECT name, host_country, format, start_date, planned_matches
FROM series WHERE start_date >= '2024-01-01' AND start_date < '2025-01-01'
ORDER BY start_date, name;

-- Q09 | All-rounders with over 1000 runs and 50 wickets by format
SELECT p.name, s.format, s.runs, s.wickets FROM player_format_stats s
JOIN players p ON p.id=s.player_id
WHERE p.role='All-rounder' AND s.runs>1000 AND s.wickets>50
ORDER BY s.runs DESC;

-- Q10 | Latest 20 completed matches
SELECT description, team1, team2, winner, margin, margin_type, venue_name, match_date
FROM match_context WHERE status='Completed'
ORDER BY match_date DESC, id DESC LIMIT 20;

-- Q11 | Batting across formats
SELECT p.name,
 SUM(CASE WHEN s.format='Test' THEN s.runs ELSE 0 END) AS test_runs,
 SUM(CASE WHEN s.format='ODI' THEN s.runs ELSE 0 END) AS odi_runs,
 SUM(CASE WHEN s.format='T20' THEN s.runs ELSE 0 END) AS t20_runs,
 ROUND(1.0*SUM(s.runs)/NULLIF(SUM(s.dismissals),0),2) AS overall_average
FROM player_format_stats s JOIN players p ON p.id=s.player_id
WHERE s.batting_innings>0 GROUP BY p.id, p.name
HAVING COUNT(DISTINCT s.format)>=2 ORDER BY overall_average DESC;

-- Q12 | International wins at home and away
WITH appearances AS (
 SELECT id, team1_id AS team_id, venue_country, winner_id FROM match_context
 WHERE status='Completed'
 UNION ALL
 SELECT id, team2_id, venue_country, winner_id FROM match_context WHERE status='Completed'
)
SELECT t.name,
 SUM(CASE WHEN a.venue_country=t.country AND a.winner_id=t.id THEN 1 ELSE 0 END) AS home_wins,
 SUM(CASE WHEN a.venue_country<>t.country AND a.winner_id=t.id THEN 1 ELSE 0 END) AS away_wins,
 SUM(CASE WHEN a.venue_country=t.country THEN 1 ELSE 0 END) AS home_matches,
 SUM(CASE WHEN a.venue_country<>t.country THEN 1 ELSE 0 END) AS away_matches
FROM appearances a JOIN teams t ON t.id=a.team_id
GROUP BY t.id,t.name ORDER BY home_wins+away_wins DESC;

-- Q13 | Consecutive batting positions with 100 combined individual runs
SELECT m.description, i.innings_no, p.name AS first_batter, q.name AS next_batter,
 b.runs+c.runs AS combined_runs
FROM batting b JOIN batting c ON c.innings_id=b.innings_id AND c.position=b.position+1
JOIN innings i ON i.id=b.innings_id JOIN match_context m ON m.id=i.match_id
JOIN players p ON p.id=b.player_id JOIN players q ON q.id=c.player_id
WHERE b.runs+c.runs>=100 AND m.status='Completed'
ORDER BY combined_runs DESC, m.match_date DESC;

-- Q14 | Venue bowling with at least four overs in each qualifying match
SELECT p.name, m.venue_name, COUNT(*) AS matches,
 ROUND(AVG(6.0*b.runs/NULLIF(b.balls,0)),2) AS mean_economy,
 ROUND(6.0*SUM(b.runs)/NULLIF(SUM(b.balls),0),2) AS aggregate_economy,
 SUM(b.wickets) AS wickets
FROM bowling_matches b JOIN players p ON p.id=b.player_id
JOIN match_context m ON m.id=b.match_id
WHERE b.balls>=24 AND m.status='Completed'
GROUP BY p.id,m.venue_id HAVING COUNT(*)>=3 ORDER BY mean_economy, wickets DESC;

-- Q15 | Batting in close matches
WITH appearances AS (
 SELECT match_id,player_id FROM fielding
 UNION SELECT match_id,player_id FROM batting_matches
 UNION SELECT match_id,player_id FROM bowling_matches
)
SELECT p.name, COUNT(*) AS close_matches_played, COUNT(b.player_id) AS matches_batted,
 ROUND(AVG(b.runs),2) AS runs_per_match_batted,
 SUM(CASE WHEN b.player_id IS NOT NULL AND m.winner_id=p.team_id THEN 1 ELSE 0 END)
 AS team_wins_when_batting
FROM appearances a JOIN players p ON p.id=a.player_id JOIN match_context m ON m.id=a.match_id
LEFT JOIN batting_matches b ON b.match_id=a.match_id AND b.player_id=a.player_id
WHERE m.status='Completed' AND ((m.margin_type='runs' AND m.margin<50)
 OR (m.margin_type='wickets' AND m.margin<5))
GROUP BY p.id ORDER BY runs_per_match_batted DESC;

-- Q16 | Annual batting performance since 2020
SELECT p.name, substr(m.match_date,1,4) AS year, COUNT(*) AS matches,
 ROUND(AVG(b.runs),2) AS runs_per_match,
 ROUND(100.0*SUM(b.runs)/NULLIF(SUM(b.balls),0),2) AS strike_rate
FROM batting_matches b JOIN players p ON p.id=b.player_id JOIN match_context m ON m.id=b.match_id
WHERE m.match_date>='2020-01-01' AND m.status='Completed'
GROUP BY p.id,substr(m.match_date,1,4) HAVING COUNT(*)>=5 ORDER BY p.name,year;

-- Q17 | Toss advantage by decision
SELECT toss_decision, COUNT(*) AS matches,
 ROUND(100.0*SUM(CASE WHEN winner_id=toss_winner_id THEN 1 ELSE 0 END)/COUNT(*),2)
 AS toss_winner_win_pct
FROM matches WHERE status='Completed' AND toss_winner_id IS NOT NULL AND winner_id IS NOT NULL
GROUP BY toss_decision ORDER BY toss_decision;

-- Q18 | Economical limited-overs bowlers
SELECT p.name, COUNT(*) AS matches, ROUND(SUM(b.balls)/6.0/COUNT(*),2) AS overs_per_match,
 ROUND(6.0*SUM(b.runs)/NULLIF(SUM(b.balls),0),2) AS economy, SUM(b.wickets) AS wickets
FROM bowling_matches b JOIN players p ON p.id=b.player_id JOIN match_context m ON m.id=b.match_id
WHERE m.format IN ('ODI','T20') AND m.status='Completed'
GROUP BY p.id HAVING COUNT(*)>=10 AND SUM(b.balls)>=12*COUNT(*)
ORDER BY economy, wickets DESC;

-- Q19 | Consistent batters since 2022, population standard deviation
SELECT p.name, COUNT(*) AS innings, ROUND(AVG(b.runs),2) AS mean_runs,
 ROUND(SQRT(MAX(0,AVG(1.0*b.runs*b.runs)-AVG(b.runs)*AVG(b.runs))),2) AS run_stddev
FROM batting b JOIN players p ON p.id=b.player_id JOIN innings i ON i.id=b.innings_id
JOIN match_context m ON m.id=i.match_id
WHERE m.match_date>='2022-01-01' AND b.balls>=10 AND m.status='Completed'
GROUP BY p.id ORDER BY run_stddev, mean_runs DESC;

-- Q20 | Matches and batting averages by format
SELECT p.name, SUM(s.matches) AS total_matches,
 SUM(CASE WHEN s.format='Test' THEN s.matches ELSE 0 END) AS test_matches,
 ROUND(MAX(CASE WHEN s.format='Test' THEN s.batting_average END),2) AS test_average,
 SUM(CASE WHEN s.format='ODI' THEN s.matches ELSE 0 END) AS odi_matches,
 ROUND(MAX(CASE WHEN s.format='ODI' THEN s.batting_average END),2) AS odi_average,
 SUM(CASE WHEN s.format='T20' THEN s.matches ELSE 0 END) AS t20_matches,
 ROUND(MAX(CASE WHEN s.format='T20' THEN s.batting_average END),2) AS t20_average
FROM player_format_stats s JOIN players p ON p.id=s.player_id
GROUP BY p.id HAVING SUM(s.matches)>=20 ORDER BY total_matches DESC, p.name;

-- Q21 | Weighted all-skill ranking by format
WITH points AS (
 SELECT p.name,s.format,
 (s.runs*.01+COALESCE(s.batting_average,0)*.5+COALESCE(s.strike_rate,0)*.3) AS batting_points,
 CASE WHEN s.bowling_balls>0 THEN s.wickets*2+
 (50-COALESCE(s.bowling_average,50))*.5+(6-COALESCE(s.economy,6))*2 ELSE 0 END AS bowling_points,
 s.catches+2*s.stumpings+2*s.run_outs AS fielding_points
 FROM player_format_stats s JOIN players p ON p.id=s.player_id
), ranked AS (
 SELECT *, RANK() OVER (PARTITION BY format ORDER BY batting_points+bowling_points+fielding_points DESC)
 AS rank_in_format FROM points
)
SELECT format,rank_in_format,name,ROUND(batting_points,2) AS batting_points,
 ROUND(bowling_points,2) AS bowling_points,fielding_points,
 ROUND(batting_points+bowling_points+fielding_points,2) AS total_points
FROM ranked WHERE rank_in_format<=10 ORDER BY format,rank_in_format;

-- Q22 | Head-to-head results and venue strategy over the latest three years
WITH recent AS (
 SELECT *,MIN(team1_id,team2_id) AS a,MAX(team1_id,team2_id) AS b
 FROM match_context WHERE status='Completed' AND winner_id IS NOT NULL
 AND match_date>=date((SELECT MAX(match_date) FROM matches),'-3 years')
), totals AS (
 SELECT a,b,COUNT(*) AS matches,
 SUM(CASE WHEN winner_id=a THEN 1 ELSE 0 END) AS a_wins,
 SUM(CASE WHEN winner_id=b THEN 1 ELSE 0 END) AS b_wins,
 AVG(CASE WHEN winner_id=a AND margin_type='runs' THEN margin END) AS a_run_margin,
 AVG(CASE WHEN winner_id=a AND margin_type='wickets' THEN margin END) AS a_wicket_margin,
 AVG(CASE WHEN winner_id=b AND margin_type='runs' THEN margin END) AS b_run_margin,
 AVG(CASE WHEN winner_id=b AND margin_type='wickets' THEN margin END) AS b_wicket_margin
 FROM recent GROUP BY a,b HAVING COUNT(*)>=5
), venue_splits AS (
 SELECT a,b,venue_id,first_batting_id,COUNT(*) AS venue_matches,
 SUM(CASE WHEN winner_id=first_batting_id THEN 1 ELSE 0 END) AS first_bat_wins
 FROM recent GROUP BY a,b,venue_id,first_batting_id
)
SELECT ta.name AS team_a,tb.name AS team_b,t.matches,t.a_wins,t.b_wins,
 ROUND(100.0*t.a_wins/t.matches,2) AS a_win_pct,
 ROUND(100.0*t.b_wins/t.matches,2) AS b_win_pct,
 ROUND(t.a_run_margin,2) AS a_avg_run_margin,ROUND(t.a_wicket_margin,2) AS a_avg_wicket_margin,
 ROUND(t.b_run_margin,2) AS b_avg_run_margin,ROUND(t.b_wicket_margin,2) AS b_avg_wicket_margin,
 v.name AS venue, f.name AS first_batting_team,s.venue_matches,s.first_bat_wins,
 s.venue_matches-s.first_bat_wins AS chasing_wins
FROM totals t JOIN venue_splits s ON s.a=t.a AND s.b=t.b
JOIN teams ta ON ta.id=t.a JOIN teams tb ON tb.id=t.b
JOIN venues v ON v.id=s.venue_id JOIN teams f ON f.id=s.first_batting_id
ORDER BY t.matches DESC,team_a,team_b,venue;

-- Q23 | Recent form from the last ten batting matches
WITH ordered AS (
 SELECT b.*,ROW_NUMBER() OVER(PARTITION BY b.player_id ORDER BY m.match_date DESC,m.id DESC) AS rn
 FROM batting_matches b JOIN match_context m ON m.id=b.match_id WHERE m.status='Completed'
), scores AS (
 SELECT i.match_id,b.player_id,COUNT(*) AS above_50
 FROM batting b JOIN innings i ON i.id=b.innings_id
 WHERE b.runs>50 GROUP BY i.match_id,b.player_id
), metrics AS (
 SELECT o.player_id,COUNT(*) AS sample_matches,AVG(CASE WHEN rn<=5 THEN runs END) AS avg_5,
 AVG(runs) AS avg_10,100.0*SUM(CASE WHEN rn<=5 THEN runs END)/
 NULLIF(SUM(CASE WHEN rn<=5 THEN balls END),0) AS sr_5,
 100.0*SUM(runs)/NULLIF(SUM(balls),0) AS sr_10,
 SUM(COALESCE(s.above_50,0)) AS scores_above_50,
 SQRT(MAX(0,AVG(1.0*runs*runs)-AVG(runs)*AVG(runs))) AS stddev
 FROM ordered o LEFT JOIN scores s ON s.match_id=o.match_id AND s.player_id=o.player_id
 WHERE rn<=10 GROUP BY o.player_id HAVING COUNT(*)=10
)
SELECT p.name,ROUND(avg_5,2) AS avg_last_5,ROUND(avg_10,2) AS avg_last_10,
 ROUND(sr_5,2) AS sr_last_5,ROUND(sr_10,2) AS sr_last_10,scores_above_50,
 ROUND(stddev,2) AS run_stddev,
 CASE WHEN avg_5>=1.2*avg_10 AND sr_5>=sr_10 THEN 'Excellent Form'
 WHEN avg_5>=avg_10 THEN 'Good Form' WHEN avg_5>=.8*avg_10 THEN 'Average Form'
 ELSE 'Poor Form' END AS form
FROM metrics x JOIN players p ON p.id=x.player_id ORDER BY avg_last_5 DESC;

-- Q24 | Successful consecutive batting partnerships
WITH pairs AS (
 SELECT MIN(s.player1_id,s.player2_id) AS a,MAX(s.player1_id,s.player2_id) AS b,s.runs
 FROM partnerships s JOIN match_context m ON m.id=(SELECT match_id FROM innings WHERE id=s.innings_id)
 JOIN batting x ON x.innings_id=s.innings_id AND x.player_id=s.player1_id
 JOIN batting y ON y.innings_id=s.innings_id AND y.player_id=s.player2_id
 WHERE ABS(x.position-y.position)=1 AND m.status='Completed'
)
SELECT p.name AS batter_1,q.name AS batter_2,COUNT(*) AS partnerships,
 ROUND(AVG(s.runs),2) AS average_runs,SUM(CASE WHEN s.runs>50 THEN 1 ELSE 0 END) AS above_50,
 MAX(s.runs) AS highest,ROUND(100.0*SUM(CASE WHEN s.runs>50 THEN 1 ELSE 0 END)/COUNT(*),2) AS success_pct
FROM pairs s JOIN players p ON p.id=s.a JOIN players q ON q.id=s.b
GROUP BY s.a,s.b HAVING COUNT(*)>=5 ORDER BY success_pct DESC,average_runs DESC;

-- Q25 | Quarterly batting trends and career phase
WITH quarters AS (
 SELECT b.player_id,CAST(substr(m.match_date,1,4) AS INTEGER) AS yr,
 CAST((CAST(substr(m.match_date,6,2) AS INTEGER)-1)/3 AS INTEGER)+1 AS qtr,
 COUNT(*) AS matches,AVG(b.runs) AS avg_runs,
 100.0*SUM(b.runs)/NULLIF(SUM(b.balls),0) AS strike_rate
 FROM batting_matches b JOIN match_context m ON m.id=b.match_id
 WHERE m.status='Completed' GROUP BY b.player_id,yr,qtr HAVING COUNT(*)>=3
), eligible AS (
 SELECT player_id FROM quarters GROUP BY player_id HAVING COUNT(*)>=6
), trends AS (
 SELECT q.*,yr*4+qtr AS time_index,
 LAG(avg_runs) OVER(PARTITION BY q.player_id ORDER BY yr,qtr) AS previous_avg
 FROM quarters q JOIN eligible e ON e.player_id=q.player_id
), slopes AS (
 SELECT player_id,
 (AVG(1.0*time_index*avg_runs)-AVG(time_index)*AVG(avg_runs))/
 NULLIF(AVG(1.0*time_index*time_index)-AVG(time_index)*AVG(time_index),0) AS slope
 FROM trends GROUP BY player_id
)
SELECT p.name,t.yr AS year,t.qtr AS quarter,t.matches,ROUND(t.avg_runs,2) AS average_runs,
 ROUND(t.strike_rate,2) AS strike_rate,ROUND(t.avg_runs-t.previous_avg,2) AS change_runs,
 CASE WHEN t.previous_avg IS NULL THEN 'First quarter'
 WHEN t.avg_runs>t.previous_avg*1.05 THEN 'Improving'
 WHEN t.avg_runs<t.previous_avg*.95 THEN 'Declining' ELSE 'Stable' END AS quarter_trend,
 ROUND(s.slope,3) AS runs_per_quarter_slope,
 CASE WHEN s.slope>.5 THEN 'Career Ascending' WHEN s.slope<-.5 THEN 'Career Declining'
 ELSE 'Career Stable' END AS career_phase
FROM trends t JOIN slopes s ON s.player_id=t.player_id JOIN players p ON p.id=t.player_id
ORDER BY p.name,t.yr,t.qtr;

