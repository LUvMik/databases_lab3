-- 1)
WITH film_rentals AS (SELECT f.release_year,
                             f.film_id,
                             f.title,
                             COUNT(r.rental_id) AS rentals_cnt
                      FROM film f
                               JOIN inventory i ON i.film_id = f.film_id
                               JOIN rental r ON r.inventory_id = i.inventory_id
                      GROUP BY f.release_year, f.film_id, f.title),
     ranked AS (SELECT *,
                       RANK() OVER (PARTITION BY release_year ORDER BY rentals_cnt DESC) AS rnk
                FROM film_rentals)
SELECT release_year,
       title,
       rentals_cnt
FROM ranked
WHERE rnk = 1
ORDER BY release_year, title;

-- 2)
SELECT a.actor_id,
       a.first_name,
       a.last_name,
       COUNT(DISTINCT fa.film_id) AS comedy_films_cnt
FROM actor a
         JOIN film_actor fa ON fa.actor_id = a.actor_id
         JOIN film_category fc ON fc.film_id = fa.film_id
         JOIN category c ON c.category_id = fc.category_id
WHERE c.name = 'Comedy'
GROUP BY a.actor_id, a.first_name, a.last_name
ORDER BY comedy_films_cnt DESC, a.last_name, a.first_name
    LIMIT 5;

-- 3)
SELECT a.actor_id,
       a.first_name,
       a.last_name
FROM actor a
WHERE NOT EXISTS (SELECT 1
                  FROM film_actor fa
                           JOIN film_category fc ON fc.film_id = fa.film_id
                           JOIN category c ON c.category_id = fc.category_id
                  WHERE fa.actor_id = a.actor_id
                    AND c.name = 'Action')
ORDER BY a.last_name, a.first_name;

-- 4)
WITH film_cat_rentals AS (SELECT c.name             AS genre,
                                 f.film_id,
                                 f.title,
                                 COUNT(r.rental_id) AS rentals_cnt
                          FROM category c
                                   JOIN film_category fc ON fc.category_id = c.category_id
                                   JOIN film f ON f.film_id = fc.film_id
                                   JOIN inventory i ON i.film_id = f.film_id
                                   JOIN rental r ON r.inventory_id = i.inventory_id
                          GROUP BY c.name, f.film_id, f.title),
     ranked AS (SELECT *,
                       RANK() OVER (PARTITION BY genre ORDER BY rentals_cnt DESC) AS rnk
                FROM film_cat_rentals)
SELECT genre,
       title,
       rentals_cnt
FROM ranked
WHERE rnk <= 3
ORDER BY genre, rnk, title;

-- 5)
WITH yearly AS (SELECT release_year,
                       COUNT(*) AS films_cnt
                FROM film
                GROUP BY release_year)
SELECT release_year,
       films_cnt,
       SUM(films_cnt) OVER (ORDER BY release_year) AS cumulative_films_cnt
FROM yearly
ORDER BY release_year;

-- 6)
WITH monthly AS (SELECT date_trunc('month', r.rental_date)::date AS month_start,
                     COUNT(*)                                 AS total_rentals,
                        COUNT(*) FILTER (
                            WHERE EXISTS (SELECT 1
                                          FROM inventory i
                                                   JOIN film_category fc ON fc.film_id = i.film_id
                                                   JOIN category c ON c.category_id = fc.category_id
                                          WHERE i.inventory_id = r.inventory_id
                                            AND c.name = 'Animation')
                            )                                    AS animation_rentals
                 FROM rental r
                 GROUP BY date_trunc('month', r.rental_date)::date)
SELECT month_start,
       total_rentals,
       animation_rentals,
       ROUND(100.0 * animation_rentals / NULLIF(total_rentals, 0), 2) AS animation_pct
FROM monthly
ORDER BY month_start;

-- 7)
WITH actor_counts AS (SELECT a.actor_id,
                             a.first_name,
                             a.last_name,
                             COUNT(DISTINCT fa.film_id) FILTER (WHERE c.name = 'Action') AS action_films_cnt,
                          COUNT(DISTINCT fa.film_id) FILTER (WHERE c.name = 'Drama')  AS drama_films_cnt
                      FROM actor a
                               LEFT JOIN film_actor fa ON fa.actor_id = a.actor_id
                               LEFT JOIN film_category fc ON fc.film_id = fa.film_id
                               LEFT JOIN category c ON c.category_id = fc.category_id
                      GROUP BY a.actor_id, a.first_name, a.last_name)
SELECT actor_id,
       first_name,
       last_name,
       action_films_cnt,
       drama_films_cnt
FROM actor_counts
WHERE action_films_cnt > drama_films_cnt
ORDER BY (action_films_cnt - drama_films_cnt) DESC, last_name, first_name;

-- 8)
SELECT cu.customer_id,
       cu.first_name,
       cu.last_name,
       SUM(p.amount) AS comedy_spend
FROM customer cu
         JOIN payment p ON p.customer_id = cu.customer_id
         JOIN rental r ON r.rental_id = p.rental_id
         JOIN inventory i ON i.inventory_id = r.inventory_id
WHERE EXISTS (SELECT 1
              FROM film_category fc
                       JOIN category c ON c.category_id = fc.category_id
              WHERE fc.film_id = i.film_id
                AND c.name = 'Comedy')
GROUP BY cu.customer_id, cu.first_name, cu.last_name
ORDER BY comedy_spend DESC, cu.last_name, cu.first_name
    LIMIT 5;

-- 9)
WITH t AS (SELECT regexp_replace(trim(address), '.*\s+(\S+)$', '\1') AS last_token
           FROM address)
SELECT regexp_replace(last_token, '[^[:alpha:]]', '', 'g') AS street_type,
       COUNT(*)                                            AS addresses_cnt
FROM t
GROUP BY 1
ORDER BY addresses_cnt DESC, street_type;


-- 10)
WITH total_by_rating AS (SELECT rating,
                                COUNT(*) AS total_films
                         FROM film
                         GROUP BY rating),
     by_rating_category AS (SELECT f.rating,
                                   c.name                    AS category_name,
                                   COUNT(DISTINCT f.film_id) AS films_cnt
                            FROM film f
                                     JOIN film_category fc ON fc.film_id = f.film_id
                                     JOIN category c ON c.category_id = fc.category_id
                            GROUP BY f.rating, c.name),
     ranked AS (SELECT brc.*,
                       ROW_NUMBER() OVER (PARTITION BY brc.rating ORDER BY brc.films_cnt DESC, brc.category_name) AS rn
                FROM by_rating_category brc)
SELECT t.rating,
       t.total_films,
       MAX(CASE WHEN r.rn = 1 THEN r.category_name END) AS top1_category,
       MAX(CASE WHEN r.rn = 1 THEN r.films_cnt END)     AS top1_films_cnt,
       MAX(CASE WHEN r.rn = 2 THEN r.category_name END) AS top2_category,
       MAX(CASE WHEN r.rn = 2 THEN r.films_cnt END)     AS top2_films_cnt,
       MAX(CASE WHEN r.rn = 3 THEN r.category_name END) AS top3_category,
       MAX(CASE WHEN r.rn = 3 THEN r.films_cnt END)     AS top3_films_cnt
FROM total_by_rating t
         LEFT JOIN ranked r
                   ON r.rating = t.rating
                       AND r.rn <= 3
GROUP BY t.rating, t.total_films
ORDER BY t.rating;
