CREATE OR REPLACE VIEW v_current_lineup AS
SELECT
    c.constructor_id,
    c.constructor_name,
    c.nationality AS team_nationality,
    d.driver_id,
    d.driver_ref,
    d.code AS driver_code,
    d.forename || ' ' || d.surname AS driver_name,
    d.nationality AS driver_nationality,
    dth.valid_from AS contract_start_date
FROM driver_team_history dth
JOIN drivers d USING (driver_id)
JOIN constructors c USING (constructor_id)
WHERE dth.valid_to IS NULL
ORDER BY c.constructor_name, driver_name;

CREATE OR REPLACE VIEW v_season_standings AS
WITH season_results AS (
	SELECT 
		rs.season_year,
		res.driver_id,
		SUM(res.points) AS season_points,
		COUNT(*) FILTER (WHERE res.position = 1) AS wins
	FROM races rs
	JOIN results res USING(race_id)
	GROUP BY rs.season_year, res.driver_id
)
SELECT 
	season_year,
	d.forename || ' ' || d.surname AS driver_name,
	season_points,
	wins,
	RANK() OVER(PARTITION BY sr.season_year ORDER BY sr.season_points DESC, sr.wins DESC) AS championship_pos
FROM season_results sr
JOIN drivers d USING(driver_id)
ORDER BY sr.season_year;

SELECT * FROM v_current_lineup;

SELECT * FROM v_season_standings WHERE championship_pos = 1 ORDER BY season_year DESC