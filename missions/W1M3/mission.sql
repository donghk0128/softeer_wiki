USE sakila;

-- 데이터 확인 1. 실습 계정과 테이블, 실제 행 수
SELECT CURRENT_USER() AS account, DATABASE() AS db_name;
SHOW GRANTS; -- SELECT 외 DML 동작 결과는 result 폴더에 첨부함.
SHOW TABLES;

SELECT 'customer' AS table_name, COUNT(*) AS row_count FROM customer
UNION ALL SELECT 'rental', COUNT(*) FROM rental
UNION ALL SELECT 'payment', COUNT(*) FROM payment
UNION ALL SELECT 'inventory', COUNT(*) FROM inventory
UNION ALL SELECT 'film', COUNT(*) FROM film
UNION ALL SELECT 'film_category', COUNT(*) FROM film_category
UNION ALL SELECT 'category', COUNT(*) FROM category
UNION ALL SELECT 'store', COUNT(*) FROM store;

-- 데이터 확인 2. NULL을 허용하는 연결 혹은 날짜 컬럼과 실제 NULL 건수
SELECT table_name, column_name
FROM information_schema.columns
WHERE table_schema = DATABASE() -- sakila. USE로 포인트하고 시작했기 때문에.
  AND table_name IN ('customer', 'rental', 'payment', 'inventory',
                     'film', 'film_category', 'category', 'store')
  AND is_nullable = 'YES'
  AND (RIGHT(column_name, 3) = '_id' OR data_type IN ('date', 'datetime', 'timestamp', 'year'))
ORDER BY table_name, column_name;

SELECT 'customer.last_update' AS column_name, COUNT(*) AS null_count
FROM customer WHERE last_update IS NULL
UNION ALL SELECT 'film.original_language_id', COUNT(*) FROM film WHERE original_language_id IS NULL
UNION ALL SELECT 'film.release_year', COUNT(*) FROM film WHERE release_year IS NULL
UNION ALL SELECT 'payment.rental_id', COUNT(*) FROM payment WHERE rental_id IS NULL
UNION ALL SELECT 'payment.last_update', COUNT(*) FROM payment WHERE last_update IS NULL
UNION ALL SELECT 'rental.return_date', COUNT(*) FROM rental WHERE return_date IS NULL;

-- STEP 0-1. 활성 고객을 성, 이름 순으로 조회하는 쿼리
SELECT customer_id, last_name, first_name, email
FROM customer
WHERE active = 1
ORDER BY last_name, first_name;

-- STEP 0-2. 대여료가 4 이상인 영화의 제목과 등급
SELECT title, rating
FROM film
WHERE rental_rate >= 4;

-- STEP 0-3. 등급별 영화 수와 평균 대여료
SELECT rating, COUNT(*) AS film_count, AVG(rental_rate) AS avg_rate
FROM film
GROUP BY rating
ORDER BY rating;

-- STEP 0-4. 고객의 이름, 이메일, 소속 매장
SELECT c.first_name, c.last_name, c.email, s.store_id
FROM customer AS c
JOIN store AS s ON s.store_id = c.store_id
ORDER BY c.customer_id;

-- STEP 0-5. 전체 영화의 평균 대여료보다 비싼 영화
SELECT film_id, title, rental_rate
FROM film
WHERE rental_rate > (SELECT AVG(rental_rate) FROM film)
ORDER BY film_id;

-- STEP 1-1. 각 카테고리 에서 얼마나 대여가 발생했고 매출은 얼마인가?
-- 사용한 테이블 rental(대여 건수 추출), inventory(rental 테이블 연결에 필요), film_category, category(카테고리명), payment(매출- 총매출 계산에 필요)
-- 대여 하나에 결제가 여러 건이어도 대여는 한 번만 세고 결제액은 모두 더한다.
SELECT c.name AS category, COUNT(DISTINCT r.rental_id) AS rentals,
       COALESCE(SUM(p.amount), 0) AS revenue
FROM category AS c
LEFT JOIN film_category AS fc ON fc.category_id = c.category_id
LEFT JOIN inventory AS i ON i.film_id = fc.film_id
LEFT JOIN rental AS r ON r.inventory_id = i.inventory_id
LEFT JOIN payment AS p ON p.rental_id = r.rental_id
GROUP BY c.category_id, c.name
ORDER BY revenue DESC, c.name;

-- STEP 1-2. 가입 후 대여 이력이 없는 고객은 누구인가?
-- 테이블 customer, rental. 
-- 고객번호를 기준으로 조인한다.
SELECT c.customer_id, c.first_name, c.last_name, c.email
FROM customer AS c
LEFT JOIN rental AS r ON r.customer_id = c.customer_id
WHERE r.rental_id IS NULL
ORDER BY c.customer_id;

-- STEP 1-2 확인 1. 전체 고객 수와 대여한 고객 수가 같은 것이 맞는지 확인.
SELECT (SELECT COUNT(*) FROM customer) AS customers,
       COUNT(DISTINCT customer_id) AS renters,
       (SELECT COUNT(*) FROM customer) - COUNT(DISTINCT customer_id) AS customer_diff
FROM rental;

-- STEP 1-2 확인 2. 대여 기록에 한 번도 등장하지 않는 고객은 몇 명인지 확인.
-- LEFT JOIN의 NULL 판정과 다른 방식으로 대여 이력이 없는 고객 수를 검산.
SELECT COUNT(*) AS never_rented
FROM customer AS c
WHERE NOT EXISTS (
    SELECT 1
    FROM rental AS r
    WHERE r.customer_id = c.customer_id
);

-- STEP 1-3. 30회 이상 대여한 고객은 얼마나 결제했는가?
-- 테이블 customer, rental, payment. 
-- 대여와 결제를 각각 고객별 한 행으로 미리 집계했다.
WITH rental_counts AS (
    SELECT customer_id, COUNT(*) AS rentals
    FROM rental
    GROUP BY customer_id
    HAVING COUNT(*) >= 30 -- 누적 30회 이상 고객만 미리 추출
),
customer_payments AS (
    SELECT customer_id, SUM(amount) AS paid
    FROM payment
    GROUP BY customer_id
)
SELECT c.customer_id, c.first_name, c.last_name, r.rentals, COALESCE(p.paid, 0) AS paid
FROM rental_counts AS r
JOIN customer AS c ON c.customer_id = r.customer_id
LEFT JOIN customer_payments AS p ON p.customer_id = c.customer_id
ORDER BY r.rentals DESC, c.customer_id;

-- STEP 1-4. 소속 매장별 활성 고객 수, 전체 대여 건수, 총 매출은 얼마인가?
-- 테이블 store, customer, rental, payment
SELECT s.store_id,
       COUNT(DISTINCT CASE WHEN c.active = 1 THEN c.customer_id END) AS active_customers,
       COUNT(CASE WHEN c.active = 1 THEN c.customer_id END) AS without_distinct,
       COUNT(DISTINCT r.rental_id) AS rentals,
       COALESCE(SUM(p.amount), 0) AS revenue
FROM store AS s
LEFT JOIN customer AS c ON c.store_id = s.store_id
LEFT JOIN rental AS r ON r.customer_id = c.customer_id
LEFT JOIN payment AS p ON p.rental_id = r.rental_id
GROUP BY s.store_id
ORDER BY s.store_id;

-- STEP 2-1. 본인의 평균 결제액보다 큰 결제는 어느 건인가?
-- CTE로 진행. 고객별 평균을 결제 한 건에 붙여 비교한다.
WITH averages AS (
    SELECT customer_id, AVG(amount) AS avg_amount
    FROM payment
    GROUP BY customer_id
)
SELECT p.customer_id, p.payment_id, p.payment_date, p.amount, a.avg_amount
FROM payment AS p
JOIN averages AS a ON a.customer_id = p.customer_id
WHERE p.amount > a.avg_amount
ORDER BY p.customer_id, p.payment_date, p.payment_id;

-- STEP 2-2. 누적 결제액 기준 등급별 고객 수와 매출
WITH totals AS (
    SELECT c.customer_id, COALESCE(SUM(p.amount), 0) AS paid
    FROM customer AS c
    LEFT JOIN payment AS p ON p.customer_id = c.customer_id
    GROUP BY c.customer_id
),
tiers AS (
    SELECT customer_id, paid,
           CASE WHEN paid >= 150 THEN 'VIP'
                WHEN paid >= 75 THEN 'NORMAL'
                ELSE 'LIGHT' END AS tier
    FROM totals
)
SELECT tier, COUNT(*) AS customers, SUM(paid) AS revenue
FROM tiers
GROUP BY tier
ORDER BY revenue DESC;

-- STEP 2-3. 결제월 사이에 빠진 달이 있는지 확인한다.
SELECT DATE_FORMAT(payment_date, '%Y-%m') AS payment_month, COUNT(*) AS payments
FROM payment
GROUP BY payment_month -- MySQL에서는 SELECT에서 정의한 별칭으로 그룹화 가능
ORDER BY payment_month;

-- STEP 2-3. 첫 결제월부터 마지막 결제월까지 빈 달도 포함해 전월 대비 증감액을 구한다.
WITH RECURSIVE monthly AS (
    SELECT CAST(DATE_FORMAT(payment_date, '%Y-%m-01') AS DATE) AS month_start,
           SUM(amount) AS revenue
    FROM payment
    GROUP BY month_start
),
calendar AS (
    SELECT MIN(month_start) AS month_start FROM monthly
    UNION ALL
    SELECT month_start + INTERVAL 1 MONTH
    FROM calendar
    WHERE month_start < (SELECT MAX(month_start) FROM monthly)
),
filled AS (
    SELECT c.month_start, COALESCE(m.revenue, 0) AS revenue
    FROM calendar AS c
    LEFT JOIN monthly AS m ON m.month_start = c.month_start
),
compared AS (
    SELECT month_start, revenue, LAG(revenue) OVER (ORDER BY month_start) AS previous_revenue
    FROM filled
)
SELECT month_start, revenue, previous_revenue, revenue - previous_revenue AS change_amount
FROM compared
ORDER BY month_start;

-- STEP 3-1. 카테고리별 매출의 합과 원본 결제 합계를 비교한다.
-- 결제를 출발점으로 삼아 누락과 중복이 상쇄되는 경우까지 결제 번호별로 검사한다.
WITH category_sales AS (
    SELECT c.category_id, COALESCE(SUM(p.amount), 0) AS revenue
    FROM category AS c
    LEFT JOIN film_category AS fc ON fc.category_id = c.category_id
    LEFT JOIN inventory AS i ON i.film_id = fc.film_id
    LEFT JOIN rental AS r ON r.inventory_id = i.inventory_id
    LEFT JOIN payment AS p ON p.rental_id = r.rental_id
    GROUP BY c.category_id
),
payment_matches AS (
    SELECT p.payment_id, COUNT(c.category_id) AS matches_count
    FROM payment AS p
    LEFT JOIN rental AS r ON r.rental_id = p.rental_id
    LEFT JOIN inventory AS i ON i.inventory_id = r.inventory_id
    LEFT JOIN film_category AS fc ON fc.film_id = i.film_id
    LEFT JOIN category AS c ON c.category_id = fc.category_id
    GROUP BY p.payment_id
),
audit AS (
    SELECT (SELECT SUM(amount) FROM payment) AS source_total,
           (SELECT SUM(revenue) FROM category_sales) AS category_total,
           COUNT(*) AS payments,
           COUNT(CASE WHEN matches_count = 0 THEN 1 END) AS missing,
           COUNT(CASE WHEN matches_count > 1 THEN 1 END) AS repeated
    FROM payment_matches
)
SELECT source_total, category_total, category_total - source_total AS difference,
       payments, missing, repeated
FROM audit;

-- STEP 3-1 근거. 대여별 결제 수와 영화별 카테고리 수의 분포를 확인한다.
SELECT 'payments per rental' AS relation_name, links, COUNT(*) AS entities
FROM (
    SELECT r.rental_id, COUNT(p.payment_id) AS links
    FROM rental AS r
    LEFT JOIN payment AS p ON p.rental_id = r.rental_id
    GROUP BY r.rental_id
) AS rental_links
GROUP BY links
UNION ALL
SELECT 'categories per film', links, COUNT(*)
FROM (
    SELECT f.film_id, COUNT(fc.category_id) AS links
    FROM film AS f
    LEFT JOIN film_category AS fc ON fc.film_id = f.film_id
    GROUP BY f.film_id
) AS film_links
GROUP BY links;

-- STEP 3-2. STEP 1-4의 소속 매장별 집계가 원본에서 따로 계산한 값과 일치하는가?
-- 테이블 store, customer, rental, payment
WITH joined AS (
    SELECT s.store_id,
           COUNT(DISTINCT CASE WHEN c.active = 1 THEN c.customer_id END) AS active_customers,
           COUNT(DISTINCT r.rental_id) AS rentals,
           COALESCE(SUM(p.amount), 0) AS revenue
    FROM store AS s
    LEFT JOIN customer AS c ON c.store_id = s.store_id
    LEFT JOIN rental AS r ON r.customer_id = c.customer_id
    LEFT JOIN payment AS p ON p.rental_id = r.rental_id
    GROUP BY s.store_id
)
SELECT j.store_id,
       j.active_customers - (
           SELECT COUNT(*)
           FROM customer AS c
           WHERE c.store_id = j.store_id AND c.active = 1
       ) AS active_diff,
       j.rentals - (
           SELECT COUNT(*)
           FROM rental AS r
           WHERE r.customer_id IN (
               SELECT customer_id FROM customer WHERE store_id = j.store_id
           )
       ) AS rental_diff,
       j.revenue - (
           SELECT COALESCE(SUM(p.amount), 0)
           FROM payment AS p
           WHERE p.customer_id IN (
               SELECT customer_id FROM customer WHERE store_id = j.store_id
           )
       ) AS revenue_diff
FROM joined AS j
ORDER BY j.store_id;

-- STEP 3-2 근거. 매장별 분류에서 빠진 고객, 대여, 결제와 이력 불일치를 확인한다.
SELECT (SELECT COUNT(*) FROM customer AS c
        LEFT JOIN store AS s ON s.store_id = c.store_id WHERE s.store_id IS NULL) AS no_store,
       (SELECT COUNT(*) FROM rental AS r
        LEFT JOIN customer AS c ON c.customer_id = r.customer_id WHERE c.customer_id IS NULL) AS orphan_rentals,
       (SELECT COUNT(*) FROM payment AS p
        LEFT JOIN customer AS c ON c.customer_id = p.customer_id WHERE c.customer_id IS NULL) AS orphan_payments,
       (SELECT COUNT(*) FROM customer AS c
        WHERE EXISTS (SELECT 1 FROM payment AS p WHERE p.customer_id = c.customer_id)
          AND NOT EXISTS (SELECT 1 FROM rental AS r WHERE r.customer_id = c.customer_id)) AS paid_only,
       (SELECT COUNT(*) FROM customer AS c
        WHERE EXISTS (SELECT 1 FROM rental AS r WHERE r.customer_id = c.customer_id)
          AND NOT EXISTS (SELECT 1 FROM payment AS p WHERE p.customer_id = c.customer_id)) AS rented_only;

-- STEP 3-3. 0원 결제와 미반납 대여가 같은 대여에서 발생했는지 확인한다.
SELECT r.return_date IS NULL AS unreturned, p.amount = 0 AS zero_amount,
       COUNT(*) AS payments, MAX(p.amount) AS max_amount
FROM payment AS p
JOIN rental AS r ON r.rental_id = p.rental_id
GROUP BY unreturned, zero_amount
ORDER BY unreturned, zero_amount;

-- 보너스 1-1. 카테고리별 매출 상위 3개 순위. 같은 매출이면 같은 순위를 부여한다.
WITH film_sales AS (
    SELECT fc.category_id, f.film_id, f.title, COALESCE(SUM(p.amount), 0) AS revenue
    FROM film_category AS fc
    JOIN film AS f ON f.film_id = fc.film_id
    LEFT JOIN inventory AS i ON i.film_id = f.film_id
    LEFT JOIN rental AS r ON r.inventory_id = i.inventory_id
    LEFT JOIN payment AS p ON p.rental_id = r.rental_id
    GROUP BY fc.category_id, f.film_id, f.title
),
ranked AS (
    SELECT *, DENSE_RANK() OVER (PARTITION BY category_id ORDER BY revenue DESC) AS sales_rank
    FROM film_sales
)
SELECT c.name AS category, r.title, r.revenue, r.sales_rank
FROM ranked AS r
JOIN category AS c ON c.category_id = r.category_id
WHERE r.sales_rank <= 3
ORDER BY c.name, r.sales_rank, r.film_id;

-- 보너스 1-2. 상위 3위 안에서 같은 순위를 공유하는 영화가 있는가?
WITH film_sales AS (
    SELECT fc.category_id, fc.film_id, COALESCE(SUM(p.amount), 0) AS revenue
    FROM film_category AS fc
    LEFT JOIN inventory AS i ON i.film_id = fc.film_id
    LEFT JOIN rental AS r ON r.inventory_id = i.inventory_id
    LEFT JOIN payment AS p ON p.rental_id = r.rental_id
    GROUP BY fc.category_id, fc.film_id
),
ranked AS (
    SELECT *, DENSE_RANK() OVER (PARTITION BY category_id ORDER BY revenue DESC) AS sales_rank
    FROM film_sales
)
SELECT c.name AS category, r.sales_rank, r.revenue, COUNT(*) AS tied_films
FROM ranked AS r
JOIN category AS c ON c.category_id = r.category_id
WHERE r.sales_rank <= 3
GROUP BY c.category_id, c.name, r.sales_rank, r.revenue
HAVING COUNT(*) > 1
ORDER BY c.name, r.sales_rank;

-- 보너스 1-3. 상관 서브쿼리로 더 높은 매출의 종류를 세어 동일한 순위를 구한다.
WITH film_sales AS (
    SELECT fc.category_id, f.film_id, f.title, COALESCE(SUM(p.amount), 0) AS revenue
    FROM film_category AS fc
    JOIN film AS f ON f.film_id = fc.film_id
    LEFT JOIN inventory AS i ON i.film_id = f.film_id
    LEFT JOIN rental AS r ON r.inventory_id = i.inventory_id
    LEFT JOIN payment AS p ON p.rental_id = r.rental_id
    GROUP BY fc.category_id, f.film_id, f.title
),
ranked AS (
    SELECT a.*,
           1 + (SELECT COUNT(DISTINCT b.revenue)
                FROM film_sales AS b
                WHERE b.category_id = a.category_id AND b.revenue > a.revenue) AS sales_rank
    FROM film_sales AS a
)
SELECT c.name AS category, r.title, r.revenue, r.sales_rank
FROM ranked AS r
JOIN category AS c ON c.category_id = r.category_id
WHERE r.sales_rank <= 3
ORDER BY c.name, r.sales_rank, r.film_id;

-- 보너스 2. 월별 소속 매장 내 결제액 상위 5명. 그레인 월 × 매장 × 고객
-- 동액이면 고객 번호가 작은 순으로 최대 5명을 선택한다.
WITH monthly AS (
    SELECT DATE_FORMAT(p.payment_date, '%Y-%m') AS payment_month,
           c.store_id, c.customer_id, SUM(p.amount) AS paid
    FROM customer AS c
    JOIN payment AS p ON p.customer_id = c.customer_id
    GROUP BY payment_month, c.store_id, c.customer_id
),
ranked AS (
    SELECT *, ROW_NUMBER() OVER (
        PARTITION BY payment_month, store_id ORDER BY paid DESC, customer_id
    ) AS position_in_store
    FROM monthly
)
SELECT payment_month, store_id, customer_id, paid, position_in_store
FROM ranked
WHERE position_in_store <= 5
ORDER BY payment_month, store_id, position_in_store;

-- 보너스 3. 고객별 최근 대여 한 건. 같은 시각이면 대여 번호가 큰 건을 선택한다.
WITH ranked AS (
    SELECT customer_id, rental_id, rental_date, inventory_id, return_date,
           ROW_NUMBER() OVER (
               PARTITION BY customer_id ORDER BY rental_date DESC, rental_id DESC
           ) AS row_num
    FROM rental
)
SELECT customer_id, rental_id, rental_date, inventory_id, return_date
FROM ranked
WHERE row_num = 1
ORDER BY customer_id;

-- 보너스 4. 고객별 결제가 있었던 달의 결제액과 해당 월까지 누적 결제액
WITH monthly AS (
    SELECT customer_id, DATE_FORMAT(payment_date, '%Y-%m') AS payment_month,
           SUM(amount) AS paid
    FROM payment
    GROUP BY customer_id, payment_month
)
SELECT customer_id, payment_month, paid,
       SUM(paid) OVER (
           PARTITION BY customer_id ORDER BY payment_month
           ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS cumulative_paid
FROM monthly
ORDER BY customer_id, payment_month;

-- 보너스 5. STEP 1-1의 실제 실행 계획에서 읽는 순서와 선택된 인덱스를 확인한다.
EXPLAIN
SELECT c.name AS category, COUNT(DISTINCT r.rental_id) AS rentals,
       COALESCE(SUM(p.amount), 0) AS revenue
FROM category AS c
LEFT JOIN film_category AS fc ON fc.category_id = c.category_id
LEFT JOIN inventory AS i ON i.film_id = fc.film_id
LEFT JOIN rental AS r ON r.inventory_id = i.inventory_id
LEFT JOIN payment AS p ON p.rental_id = r.rental_id
GROUP BY c.category_id, c.name
ORDER BY revenue DESC, c.name;