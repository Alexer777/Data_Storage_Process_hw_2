--Запрос 1: Вывести все уникальные бренды, у которых есть хотя бы один продукт со стандартной стоимостью выше 1500 долларов, и суммарными продажами не менее 1000 единиц.

SELECT p.brand
FROM product p
JOIN order_items oi ON p.product_id = oi.product_id
WHERE p.standard_cost > 1500
  AND p.brand IS NOT NULL
GROUP BY p.brand
HAVING SUM(oi.quantity) >= 1000;

--Запрос 2: Для каждого дня в диапазоне с 2017-04-01 по 2017-04-09 включительно вывести количество подтвержденных онлайн-заказов и количество уникальных клиентов, совершивших эти заказы.

SELECT 
    order_date,
    COUNT(order_id) AS order_count,
    COUNT(DISTINCT customer_id) AS unique_customers
FROM orders
WHERE order_date BETWEEN '2017-04-01' AND '2017-04-09'
  AND online_order = true
  AND order_status = 'Approved'
GROUP BY order_date
ORDER BY order_date;

--Запрос 3: Вывести профессии клиентов:
--из сферы IT, чья профессия начинается с Senior;
--из сферы Financial Services, чья профессия начинается с Lead.
--Для обеих групп учитывать только клиентов старше 35 лет. Объединить выборки с помощью UNION ALL.
SELECT 
    customer_id,
    first_name,
    last_name,
    job_title,
    job_industry_category
FROM customer
WHERE job_industry_category = 'IT'
  AND job_title LIKE 'Senior%'
  AND DATE_PART('year', AGE(CURRENT_DATE, DOB)) > 35
UNION ALL
SELECT 
    customer_id,
    first_name,
    last_name,
    job_title,
    job_industry_category
FROM customer
WHERE job_industry_category = 'Financial Services'
  AND job_title LIKE 'Lead%'
  AND DATE_PART('year', AGE(CURRENT_DATE, DOB)) > 35;

--Запрос 4: Вывести бренды, которые были куплены клиентами из сферы Financial Services, но не были куплены клиентами из сферы IT.

SELECT DISTINCT p.brand
FROM product p
JOIN order_items oi ON p.product_id = oi.product_id
JOIN orders o ON oi.order_id = o.order_id
JOIN customer c ON o.customer_id = c.customer_id
WHERE c.job_industry_category = 'Financial Services'
  AND p.brand IS NOT NULL
EXCEPT
SELECT DISTINCT p.brand
FROM product p
JOIN order_items oi ON p.product_id = oi.product_id
JOIN orders o ON oi.order_id = o.order_id
JOIN customer c ON o.customer_id = c.customer_id
WHERE c.job_industry_category = 'IT'
  AND p.brand IS NOT NULL;

--Запрос 5: Вывести 10 клиентов (ID, имя, фамилия), которые совершили наибольшее количество онлайн-заказов (в штуках) брендов Giant Bicycles, Norco Bicycles, Trek Bicycles, при условии, что они активны и имеют оценку имущества (property_valuation) выше среднего среди клиентов из того же штата.
WITH state_avg_property AS (
    SELECT 
        state, 
        AVG(property_valuation) AS avg_valuation
    FROM customer
    WHERE deceased_indicator = 'N'
    GROUP BY state
)
SELECT 
    c.customer_id,
    c.first_name,
    c.last_name,
    COUNT(DISTINCT o.order_id) AS order_count
FROM customer c
JOIN orders o ON c.customer_id = o.customer_id
JOIN order_items oi ON o.order_id = oi.order_id
JOIN product p ON oi.product_id = p.product_id
JOIN state_avg_property sap ON c.state = sap.state
WHERE o.online_order = true
  AND p.brand IN ('Giant Bicycles', 'Norco Bicycles', 'Trek Bicycles')
  AND c.deceased_indicator = 'N'
  AND c.property_valuation > sap.avg_valuation
GROUP BY c.customer_id, c.first_name, c.last_name
ORDER BY order_count DESC
LIMIT 10;

--Запрос 6: Вывести всех клиентов (ID, имя, фамилия), у которых нет подтвержденных онлайн-заказов за последний год, но при этом они владеют автомобилем и их сегмент благосостояния не Mass Customer.
SELECT 
    c.customer_id,
    c.first_name,
    c.last_name
FROM customer c
WHERE c.owns_car = 'Yes'
  AND c.wealth_segment != 'Mass Customer'
  AND c.deceased_indicator = 'N'
  AND NOT EXISTS (
    SELECT 1
    FROM orders o
    WHERE o.customer_id = c.customer_id
      AND o.online_order = true
      AND o.order_status = 'Approved'
      AND o.order_date >= CURRENT_DATE - INTERVAL '1 year'
  );

--Запрос 7: Вывести всех клиентов из сферы 'IT' (ID, имя, фамилия), которые купили 2 из 5 продуктов с самой высокой list_price в продуктовой линейке Road.
WITH top_road_products AS (
    SELECT  product_id
    FROM product
    WHERE product_line = 'Road'
    ORDER BY list_price DESC
    LIMIT 5
),
customer_purchased_counts AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        COUNT(DISTINCT p.product_id) AS purchased_count
    FROM customer c
    JOIN orders o ON c.customer_id = o.customer_id
    JOIN order_items oi ON o.order_id = oi.order_id
    JOIN top_road_products p ON oi.product_id = p.product_id
    WHERE c.job_industry_category = 'IT'
      AND o.order_status = 'Approved'
    GROUP BY c.customer_id, c.first_name, c.last_name
    HAVING COUNT(DISTINCT p.product_id) >= 2
)
SELECT 
    customer_id,
    first_name,
    last_name
FROM customer_purchased_counts;

--Запрос 8: Вывести клиентов (ID, имя, фамилия, сфера деятельности) из сфер IT или Health, которые совершили не менее 3 подтвержденных заказов в период 2017-01-01 по 2017-03-01, и при этом их общий доход от этих заказов превышает 10 000 долларов. Разделить вывод на две группы (IT и Health) с помощью UNION.
WITH customer_order_stats AS (
    SELECT 
        o.customer_id,
        COUNT(DISTINCT o.order_id) AS order_count,
        SUM(oi.item_list_price_at_sale * oi.quantity) AS total_revenue
    FROM orders o
    JOIN order_items oi ON o.order_id = oi.order_id
    WHERE o.order_date BETWEEN '2017-01-01' AND '2017-03-01' AND o.order_status = 'Approved'
    GROUP BY o.customer_id
    HAVING COUNT(DISTINCT o.order_id) >= 3 AND SUM(oi.item_list_price_at_sale * oi.quantity) > 10000)
SELECT 
    c.customer_id,
    c.first_name,
    c.last_name,
    c.job_industry_category
FROM customer c
JOIN customer_order_stats cos ON c.customer_id = cos.customer_id
WHERE c.job_industry_category = 'IT'
UNION
SELECT 
    c.customer_id,
    c.first_name,
    c.last_name,
    c.job_industry_category
FROM customer c
JOIN customer_order_stats cos ON c.customer_id = cos.customer_id
WHERE c.job_industry_category = 'Health';