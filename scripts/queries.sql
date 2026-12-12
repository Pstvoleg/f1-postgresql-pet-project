-- 1. Топ-10 пилотов (> 20 стартов) по сумме очков: старты, победы, подиумы и средние очки за гонку
SELECT 
	d.forename || ' ' || d.surname AS driver_name,
	SUM(r.points) AS total_points,
	COUNT(r.driver_id) AS starts,
	COUNT(*) FILTER (WHERE r.position = 1) AS victories,
	COUNT(*) FILTER (WHERE r.position <= 3 AND r.position <> 0) AS podiums,
	ROUND(AVG(r.points), 2) AS avg_points
FROM results r
JOIN drivers d USING(driver_id)
JOIN race_end_status es USING(status_id)
WHERE es.status NOT IN ('Did not start', 'Withdrew')
GROUP BY d.driver_id, d.forename, d.surname
HAVING COUNT(r.driver_id) > 20
ORDER BY SUM(r.points) DESC, COUNT(r.driver_id) DESC, COUNT(*) FILTER (WHERE r.position = 1) DESC
LIMIT 10;

-- 2. Статусы завершения гонки из справочника, не встречавшиеся в сезонах 2018–2026 (LEFT JOIN)

SELECT
    es.status_id,
    es.status
FROM race_end_status es
LEFT JOIN results r USING (status_id)
WHERE r.status_id IS NULL
ORDER BY es.status_id;

-- 3. Трассы из справочника circuits, не принимавшие Гран-при в 2018–2026 гг. (RIGHT JOIN)

SELECT
    c.circuit_id,
    c.circuit_name,
    c.location,
    c.country
FROM races r
RIGHT JOIN circuits c USING (circuit_id)
WHERE r.race_id IS NULL
ORDER BY c.country, c.circuit_name;

-- 4. Аудит справочника конструкторов и истории контрактов на несвязанные записи (FULL OUTER JOIN; ожидается 0 строк)

SELECT
    c.constructor_id,
    c.constructor_name,
    dth.history_id
FROM constructors c
FULL OUTER JOIN driver_team_history dth USING(constructor_id)
WHERE c.constructor_id IS NULL OR dth.history_id IS NULL;

-- 5. Места с 6-го по 10-е среди трасс с долей сходов (DNF rate) выше средней по чемпионату (скалярный подзапрос в HAVING, LIMIT/OFFSET)

SELECT
	c.circuit_id,
	c.circuit_name,
	ROUND((1 - COUNT(res.position) * 1.0 / COUNT(*)), 2) AS DNF_rate
FROM circuits c
JOIN races r USING(circuit_id)
JOIN results res USING(race_id)
JOIN race_end_status es USING(status_id)
WHERE es.status NOT IN ('Did not start', 'Withdrew')
GROUP BY c.circuit_id, c.circuit_name
HAVING (1 - COUNT(res.position) * 1.0 / COUNT(*)) > (
	SELECT (1 - COUNT(res.position) * 1.0 / COUNT(*))
	FROM circuits c
	JOIN races r USING(circuit_id)
	JOIN results res USING(race_id)
	JOIN race_end_status es USING(status_id)
	WHERE es.status NOT IN ('Did not start', 'Withdrew')
)
ORDER BY DNF_rate DESC, c.circuit_name
LIMIT 5 OFFSET 5;

-- 6. Пилоты без единого схода из-за коробки передач, трансмиссии или силовой установки (NOT EXISTS)

SELECT d.driver_ref
FROM drivers d
WHERE NOT EXISTS (
		SELECT 1
		FROM race_end_status es
		JOIN results res USING(status_id)
		WHERE es.status IN('Gearbox', 'Transmission', 'Engine', 'Power Unit') 
			AND res.driver_id = d.driver_id
		)
GROUP BY d.driver_ref;

-- 7. Внутрикомандные дуэли напарников на каждом этапе: победитель пары и разрыв в позициях (SELF JOIN)

SELECT 
	d1.driver_ref AS winner_driver, 
	r1.position AS winner_pos, 
	d2.driver_ref AS teammate_driver,
	r2.position AS teammate_pos,
	c.constructor_name,
	(r2.position - r1.POSITION) AS position_gap, 
	rs.race_name,
	rs.season_year
FROM results r1 
JOIN results r2 ON r1.race_id = r2.race_id 
	AND r1.constructor_id = r2.constructor_id
	AND r1.position < r2.POSITION
JOIN races rs ON rs.race_id = r1.race_id
JOIN drivers d1 ON r1.driver_id = d1.driver_id
JOIN drivers d2 ON r2.driver_id = d2.driver_id
JOIN constructors c ON r1.constructor_id = c.constructor_id
ORDER BY rs.race_date;

-- 8. Победы обладателей поулов на европейских этапах со стартом ниже 5-й позиции и ниже любого победителя сезона 2023 (IN, ANY, ALL)

SELECT 
	d.driver_ref,
	res.grid,
	rs.season_year,
	rs.race_name
FROM drivers d
JOIN results res USING(driver_id)
JOIN races rs USING(race_id)
JOIN circuits c USING(circuit_id)
WHERE res.grid > 5 AND position = 1
	AND c.country IN ('Italy', 'UK', 'Monaco', 'Belgium', 'Hungary')
	AND res.driver_id = ANY ( 
		SELECT driver_id
		FROM results
		WHERE grid = 1
	)
	AND res.grid > ALL (
    	SELECT res2.grid
    	FROM results res2
    	JOIN races r2 USING (race_id)
    	WHERE res2.position = 1
			AND r2.season_year = 2023
	)
ORDER BY rs.race_date;

-- 9. Итоговый личный зачёт пилотов по каждому сезону с учётом побед (CTE + RANK, DENSE_RANK, ROW_NUMBER)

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
	RANK() OVER(PARTITION BY sr.season_year ORDER BY sr.season_points DESC, sr.wins DESC) AS rank_pos,
	DENSE_RANK() OVER(PARTITION BY sr.season_year ORDER BY sr.season_points DESC, sr.wins DESC) AS dense_rank_pos,
	ROW_NUMBER() OVER(PARTITION BY sr.season_year ORDER BY sr.season_points DESC, sr.wins DESC) AS row_number
FROM season_results sr
JOIN drivers d USING(driver_id)
ORDER BY sr.season_year, rank_pos;

-- 10. Накопительный итог очков каждого пилота по ходу сезона от этапа к этапу (SUM OVER с рамкой ROWS)

SELECT 
	rs.season_year, 
	rs.round_num,
	d.forename || ' ' || d.surname AS driver_name,
	res.points,
	SUM(res.points) OVER(PARTITION BY rs.season_year, res.driver_id 
		ORDER BY rs.round_num, rs.race_id 
		ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS cumulative_points
FROM results res
JOIN drivers d USING(driver_id)
JOIN races rs USING(race_id)
ORDER BY rs.season_year, res.driver_id, rs.round_num;

-- 11. Динамика формы пилота между этапами: прошлая позиция, дельта очков и результат следующей гонки (LAG, LEAD)

SELECT 
	rs.season_year,
    rs.round_num,
    rs.race_name,
    d.forename || ' ' || d.surname AS driver_name,
    res.position AS actual_position,
	LAG(res.position) OVER(PARTITION BY rs.season_year, res.driver_id ORDER BY rs.round_num, rs.race_id) AS previous_position,
	res.points AS actual_points,
	res.points - LAG(res.points, 1, 0) OVER(PARTITION BY rs.season_year, res.driver_id ORDER BY rs.round_num, rs.race_id) AS points_delta,
	LEAD(res.points) OVER(PARTITION BY rs.season_year, res.driver_id ORDER BY rs.round_num, rs.race_id) AS future_points
FROM results res
JOIN drivers d USING(driver_id)
JOIN races rs USING(race_id)
ORDER BY rs.season_year, driver_name, rs.round_num;

-- 12. Отставание каждого пилота от лидера сезона и сравнение со средним баллом пелотона (FIRST_VALUE, AVG OVER)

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
	sr.season_year,
	d.forename || ' ' || d.surname AS driver_name,
	sr.season_points,
	FIRST_VALUE(sr.season_points) OVER(PARTITION BY sr.season_year ORDER BY sr.season_points DESC) AS leader_points,
	FIRST_VALUE(d.forename || ' ' || d.surname) OVER(PARTITION BY sr.season_year ORDER BY sr.season_points DESC) AS season_leader,
	FIRST_VALUE(sr.season_points) OVER(PARTITION BY sr.season_year ORDER BY sr.season_points DESC) - sr.season_points AS points_gap,
	ROUND(AVG(sr.season_points) OVER(PARTITION BY sr.season_year), 1) AS avg_season_points
FROM season_results sr
JOIN drivers d USING(driver_id)
ORDER BY sr.season_year, sr.season_points DESC, driver_name;

-- 13. Историческая родословная команд и суммарные очки всей ветки переименований (WITH RECURSIVE)

WITH RECURSIVE history AS(
	SELECT 
		constructor_id AS root_id,
		constructor_id,
		constructor_name,
		1 AS generation,
		constructor_name AS path
	FROM constructors
	WHERE predecessor_id IS NULL
	UNION ALL
	SELECT
		h.root_id,
		c.constructor_id,
		c.constructor_name,
		h.generation + 1,
		h.path || ' > ' || c.constructor_name AS path 
	FROM constructors c
	JOIN history h ON c.predecessor_id = h.constructor_id 
),
latest_path AS(
	SELECT DISTINCT ON(root_id)
		root_id,
		generation AS lineage_length,
		path AS full_path
	FROM history
	ORDER BY root_id, generation DESC
)
SELECT 
	lp.full_path,
	lp.lineage_length,
	SUM(res.points) AS lineage_points
FROM latest_path lp
JOIN history h ON lp.root_id = h.root_id
LEFT JOIN results res ON res.constructor_id = h.constructor_id
GROUP BY lp.root_id, lp.full_path, lp.lineage_length
ORDER BY lineage_points DESC;

-- 14. Аудит целостности SCD Type 2: поиск гонок вне действующего контракта пилота на дату этапа (ожидается 0 строк)

SELECT
	rs.race_name, 
	rs.race_date,
	d.forename || ' ' || d.surname AS driver_name,
	c_res.constructor_name AS result_team,
    c_dth.constructor_name AS history_team,
    dth.valid_from,
    dth.valid_to
FROM results res
JOIN races rs USING(race_id)
JOIN drivers d USING(driver_id)
JOIN constructors c_res ON res.constructor_id = c_res.constructor_id 
LEFT JOIN driver_team_history dth ON 
	dth.driver_id = res.driver_id
	AND rs.race_date BETWEEN dth.valid_from AND COALESCE(dth.valid_to, '9999-12-31'::date)
LEFT JOIN constructors c_dth ON
	c_dth.constructor_id = dth.constructor_id
WHERE dth.history_id IS NULL OR res.constructor_id <> dth.constructor_id;

-- 15. Рейтинг надёжности команд (>= 50 этапов) по доле двойных финишей обоих болидов (CTE + FILTER)

WITH team_race_stats AS (
	SELECT
		c.constructor_name,
		res.race_id,
		COUNT(res.position) AS cars_finished
	FROM results res
	JOIN race_end_status es USING(status_id)
	JOIN constructors c USING(constructor_id)
	WHERE es.status NOT IN ('Did not start', 'Withdrew')
	GROUP BY c.constructor_name, res.race_id
)
SELECT 
	constructor_name,
	COUNT(*) AS total_races,
	COUNT(*) FILTER (WHERE cars_finished = 2) AS double_finishes,
	ROUND( COUNT(*) FILTER (WHERE cars_finished = 2) * 100.0 /COUNT(*),2) AS double_finish_rate
FROM team_race_stats
GROUP BY constructor_name
HAVING COUNT(*) >= 50
ORDER BY double_finish_rate DESC, constructor_name;