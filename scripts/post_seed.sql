UPDATE constructors AS curr
SET predecessor_id = prev.constructor_id
FROM (VALUES
    ('racing_point', 'force_india'),
    ('aston_martin', 'racing_point'),
    ('alphatauri',   'toro_rosso'),
    ('rb',           'alphatauri'),
    ('alpine',       'renault'),
    ('alfa',         'sauber'),
    ('audi',         'alfa')
) AS lineage(curr_ref, prev_ref)
JOIN constructors AS prev ON prev.constructor_ref = lineage.prev_ref
WHERE curr.constructor_ref = lineage.curr_ref;

TRUNCATE TABLE driver_team_history RESTART IDENTITY;

WITH driver_races AS (
    SELECT
        res.driver_id,
        res.constructor_id,
        r.race_date
    FROM results res
    JOIN races r ON r.race_id = res.race_id
),
stint_flags AS (
    SELECT
        driver_id,
        constructor_id,
        race_date,
        CASE
            WHEN LAG(constructor_id) OVER (PARTITION BY driver_id ORDER BY race_date) IS DISTINCT FROM constructor_id
            THEN 1
            ELSE 0
        END AS is_new_stint
    FROM driver_races
),
stint_groups AS (
    SELECT
        driver_id,
        constructor_id,
        race_date,
        SUM(is_new_stint) OVER (PARTITION BY driver_id ORDER BY race_date) AS stint_num
    FROM stint_flags
),
stint_periods AS (
    SELECT
        driver_id,
        constructor_id,
        MIN(race_date) AS valid_from,
        MAX(race_date) AS last_race_date
    FROM stint_groups
    GROUP BY driver_id, constructor_id, stint_num
),
stint_timeline AS (
    SELECT
        driver_id,
        constructor_id,
        valid_from,
        last_race_date,
        LEAD(valid_from) OVER (PARTITION BY driver_id ORDER BY valid_from) AS next_valid_from,
        MAX(last_race_date) OVER () AS latest_race_date
    FROM stint_periods
)
INSERT INTO driver_team_history (driver_id, constructor_id, valid_from, valid_to, is_current)
SELECT
    driver_id,
    constructor_id,
    valid_from,
    CASE
        WHEN next_valid_from IS NOT NULL
            THEN GREATEST(valid_from, (next_valid_from - INTERVAL '1 day')::date)
        WHEN last_race_date < latest_race_date
            THEN last_race_date
        ELSE NULL
    END AS valid_to,
    (next_valid_from IS NULL AND last_race_date = latest_race_date) AS is_current
FROM stint_timeline
ORDER BY driver_id, valid_from;