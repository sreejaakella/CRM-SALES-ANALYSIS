-- descriptive analysis
-- What is the total number of opportunities and 
-- how many are Won, Lost, Engaging, and Prospecting?

select count(*) as total_opportunities,
count(case when deal_stage='Won' then 1 end) as Won,
count(case when deal_stage='Lost' then 1 end) as Lost,
count(case when deal_stage='Engaging' then 1 end) as Engaging,
count(case when deal_stage='Prospecting' then 1 end) as Engaging
from fact_sales_pipeline_clean;

-- 2. What is the total revenue from closed-won deals?
SELECT SUM(sp.close_value) AS total_revenue
FROM fact_sales_master_clean AS mc
JOIN fact_sales_pipeline_clean AS sp
    ON mc.opportunity_id = sp.opportunity_id
WHERE sp.deal_stage = 'Won';

-- 3. What is the overall win rate?
SELECT
    COUNT(CASE WHEN sp.deal_stage = 'Won' THEN 1 END) * 100.0
    / COUNT(*) AS win_rate
FROM fact_sales_pipeline_clean AS sp;

-- 4. What is the average deal size for Won vs. Lost deals?
SELECT
    AVG(CASE 
        WHEN sp.deal_stage = 'Won' 
        THEN sp.close_value 
    END) AS avg_won_deal_size,

    AVG(CASE 
        WHEN sp.deal_stage = 'Lost' 
        THEN sp.close_value 
    END) AS avg_lost_deal_size
FROM fact_sales_pipeline_clean AS sp;

-- 5. What is the average sales cycle length overall, and for Won vs. Lost deals?
SELECT 
    deal_stage,
    AVG(DATEDIFF(close_date, engage_date)) AS avg_sales_cycle_days
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won', 'Lost')
GROUP BY deal_stage;

-- 6. What is the win rate, revenue, deal volume, average deal size, 
-- and average cycle length for each regional office (Central, East, West)?

SELECT 
    sm.regional_office,
    
    -- Win rate
    SUM(CASE WHEN sp.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 
        / COUNT(*) AS win_rate,

    -- Revenue
    SUM(sm.revenue) AS revenue,

    -- Deal volume
    COUNT(sp.opportunity_id) AS deal_volume,

    -- Average deal size
    AVG(sp.close_value) AS avg_deal_size,

    -- Average cycle length
    AVG(DATEDIFF(sp.close_date, sp.engage_date)) AS avg_cycle_length

FROM fact_sales_master_clean sm
JOIN fact_sales_pipeline_clean sp
    ON sp.opportunity_id = sm.opportunity_id

GROUP BY sm.regional_office
order by win_rate desc;
    
-- 
-- 7. What is the win rate, revenue, deal volume, average deal size, and average cycle length for each sales agent?
SELECT 
    sm.sales_agent,

    SUM(CASE 
        WHEN sm.deal_stage = 'Won' THEN 1 
        ELSE 0 
    END) * 100.0 / COUNT(*) AS win_rate,

    SUM(sm.revenue) AS revenue,

    COUNT(sp.opportunity_id) AS deal_volume,

    AVG(sp.close_value) AS avg_deal_size,

    AVG(DATEDIFF(sp.close_date, sp.engage_date)) AS avg_cycle_length

FROM fact_sales_master_clean sm
JOIN fact_sales_pipeline_clean sp
    ON sp.opportunity_id = sm.opportunity_id

GROUP BY sm.sales_agent
ORDER BY win_rate DESC;

-- 8. Who are the top 5 and bottom 5 agents by win rate and revenue?
SELECT 
    sales_agent,
    SUM(CASE WHEN deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate,
    SUM(revenue) AS revenue
FROM fact_sales_master_clean
GROUP BY sales_agent
order by win_rate desc
limit 5;

-- 8. Who are the tbottom 5 agents by win rate and revenue?
SELECT 
    sales_agent,
    SUM(CASE WHEN deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate,
    SUM(revenue) AS revenue
FROM fact_sales_master_clean
GROUP BY sales_agent
order by win_rate asc
limit 5;

-- What is the win rate by product series (GTX, MG, GTK)?
SELECT 
    sm.product,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate
FROM fact_sales_master_clean AS sm
group by sm.product
order by win_rate desc;

-- 11. What is the win rate, revenue, 
-- and deal volume for each account sector (technology, medical, retail, etc.)?
select 
    sm.sector,
    SUM(CASE 
        WHEN sm.deal_stage = 'Won' THEN 1 
        ELSE 0 
    END) * 100.0 / COUNT(*) AS win_rate,

    SUM(sm.revenue) AS revenue

FROM fact_sales_master_clean sm
JOIN fact_sales_pipeline_clean sp
    ON sp.opportunity_id = sm.opportunity_id

GROUP BY sm.sector
ORDER BY win_rate DESC;

-- 
-- 12. What is the win rate for subsidiary accounts vs. independent accounts?
select 
ac.subsidiary_of,
SUM(CASE 
        WHEN mc.deal_stage = 'Won' THEN 1 
        ELSE 0 
    END) * 100.0 / COUNT(*) AS win_rate 
    from fact_sales_master_clean as mc
    join dim_accounts_clean ac
    on mc.account=ac.account
    group by ac.subsidiary_of
    order by win_rate desc;
    
    -- . How many deals have missing account data, 
    -- and what is the win rate and average cycle length for those vs. 
    -- complete data?
    
    -- 13. What is the win rate, revenue, deal volume, average deal size, and average 
    -- cycle length for each deal size band (<$1K, $1K–$5K, $5K–$10K, >$10K)?
SELECT
    CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value >= 1000 AND sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value >= 5000 AND sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END AS deal_size_band,

    SUM(CASE 
        WHEN sm.deal_stage = 'Won' THEN 1 
        ELSE 0 
    END) * 100.0 / COUNT(*) AS win_rate,

    SUM(CASE 
        WHEN sm.deal_stage = 'Won' THEN sm.close_value 
        ELSE 0 
    END) AS revenue,

    COUNT(*) AS deal_volume,

    AVG(sm.close_value) AS average_deal_size,

    AVG(DATEDIFF(sm.close_date, sm.engage_date)) AS average_cycle_length

FROM fact_sales_master_clean AS sm

GROUP BY
    CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value >= 1000 AND sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value >= 5000 AND sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END

ORDER BY MIN(sm.close_value)


-- 14. What is the distribution of sales cycle lengths (bucketed by days)?
SELECT
    CASE
        WHEN DATEDIFF(close_date, engage_date) <= 30 THEN '0-30 days'
        WHEN DATEDIFF(close_date, engage_date) <= 60 THEN '31-60 days'
        WHEN DATEDIFF(close_date, engage_date) <= 90 THEN '61-90 days'
        WHEN DATEDIFF(close_date, engage_date) <= 120 THEN '91-120 days'
        ELSE '121+ days'
    END AS sales_cycle_bucket,
    
    COUNT(*) AS deal_count

FROM fact_sales_master_clean

WHERE close_date IS NOT NULL
  AND engage_date IS NOT NULL

GROUP BY sales_cycle_bucket
ORDER BY deal_count DESC;

-- 15. What is the win rate and revenue trend by quarter?
SELECT 
    YEAR(close_date) AS year,
    QUARTER(close_date) AS quarter,

    SUM(
        CASE 
            WHEN sm.deal_stage = 'Won' THEN 1 
            ELSE 0 
        END
    ) * 100.0 / COUNT(*) AS win_rate

FROM fact_sales_master_clean AS sm
WHERE YEAR(close_date) IS NOT NULL
  AND QUARTER(close_date) IS NOT NULL

GROUP BY YEAR(close_date), QUARTER(close_date)
ORDER BY year, quarter;
    
-- 16. How many deals are in each stage (Prospecting, Engaging, Won, Lost), and what is the average deal size per stage?
SELECT
    deal_stage,
    COUNT(*) AS deal_count,
    AVG(close_value) AS average_deal_size
FROM fact_sales_master_clean
GROUP BY deal_stage;

-- 17. Which agents have the most open deals (Engaging + Prospecting)?
SELECT
    sales_agent,
    COUNT(*) AS open_deals
FROM fact_sales_master_clean
WHERE deal_stage IN ('Engaging', 'Prospecting')
GROUP BY sales_agent
ORDER BY open_deals DESC;
-- 

-- diagnostic questions
-- Why is Central underperforming?
-- Which specific agents in Central have the lowest win rates?
SELECT 
    sm.sales_agent,
    SUM(CASE 
        WHEN sm.deal_stage = 'Won' THEN 1 
        ELSE 0 
    END) AS won,

    SUM(CASE 
        WHEN sm.deal_stage = 'Lost' THEN 1 
        ELSE 0 
    END) AS lost,

    SUM(CASE 
        WHEN sm.deal_stage = 'Won' THEN 1 
        ELSE 0 
    END) * 100.0 / COUNT(*) AS win_rate

FROM fact_sales_master_clean sm
GROUP BY sm.sales_agent;

--  Does Central have a higher proportion of small deals (<$1K) compared to other regions?
select 
sm.regional_office,
CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value >= 1000 AND sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value >= 5000 AND sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END as deal_size,
    count(*) as total_deals
    from fact_sales_master_clean sm
GROUP BY sm.regional_office,deal_size
ORDER BY total_deals DESC;

-- Is Central's underperformance consistent across all quarters, or did it decline recently?
SELECT
    YEAR(sm.close_date) AS year,
    QUARTER(sm.close_date) AS quarter,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate
FROM fact_sales_master_clean AS sm
WHERE sm.regional_office = 'Central'
  AND sm.close_date IS NOT NULL
GROUP BY YEAR(sm.close_date), QUARTER(sm.close_date)
ORDER BY year, quarter;

-- 2a) Does East have a higher proportion of $1K-$10K deals compared to other regions?
select 
sm.regional_office,
case 
 WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value >= 1000 AND sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value >= 5000 AND sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END as deal_size,
    count(*) as total_deals
from fact_sales_master_clean as sm
group by sm.regional_office,deal_size
order by total_deals desc;

--  Does East have a higher proportion of high-win products (GTX) compared to other regions?
SELECT 
    sm.regional_office,
    COUNT(CASE WHEN sm.product LIKE 'GTX%' THEN 1 END) * 100.0 / COUNT(*) AS gtx_proportion
FROM fact_sales_master_clean sm
GROUP BY sm.regional_office
order by gtx_proportion desc;

-- PRODUCT PERFORMANCE
-- a) Does GTX have a higher proportion of $1K-$10K deals 
-- (the sweet spot) compared to MG and GTK?
SELECT 
    sm.product,
    CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END AS deal_size,
    COUNT(*) AS total_deals
FROM fact_sales_master_clean AS sm
GROUP BY 
    sm.product,
    CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END
ORDER BY total_deals DESC; 

--  Does GTX perform better in specific regions?
select 
sm.regional_office,
count(*) as total_sales
from fact_sales_master_clean as sm
WHERE sm.product LIKE 'GTX%'
group by sm.regional_office;

--  Does GTX have a different sales cycle length compared to MG and GTK?
SELECT
    CASE
        WHEN sm.product LIKE 'GTX%' THEN 'GTX'
        WHEN sm.product LIKE 'MG%' THEN 'MG'
        WHEN sm.product LIKE 'GTK%' THEN 'GTK'
    END AS product_group,
    ROUND(AVG(DATEDIFF(sm.close_date, sm.engage_date)), 2) AS avg_sales_cycle
FROM fact_sales_master_clean AS sm
WHERE sm.product LIKE 'GTX%'
   OR sm.product LIKE 'MG%'
   OR sm.product LIKE 'GTK%'
GROUP BY
    CASE
        WHEN sm.product LIKE 'GTX%' THEN 'GTX'
        WHEN sm.product LIKE 'MG%' THEN 'MG'
        WHEN sm.product LIKE 'GTK%' THEN 'GTK'
    END
ORDER BY avg_sales_cycle DESC;

-- 1a) Are large deals (>$10K) concentrated in specific regions?
SELECT 
    sm.regional_office,
    COUNT(sm.close_value) AS large_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value > 10000
GROUP BY sm.regional_office;

-- 1b) Are large deals (>$10K) associated with specific products?
SELECT 
    sm.product,
    COUNT(sm.close_value) AS large_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value > 10000
GROUP BY sm.product;

-- 1c) Are large deals (>$10K) concentrated with specific agents?
SELECT 
    sm.sales_agent,
    COUNT(sm.close_value) AS large_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value > 10000
GROUP BY sm.sales_agent;

-- 2a) Are small deals (<$1K) concentrated in specific regions?
SELECT 
    sm.regional_office,
    COUNT(sm.close_value) AS small_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value < 1000
GROUP BY sm.regional_office;

-- 2b) Are small deals (<$1K) associated with specific products?
SELECT 
    sm.product,
    COUNT(sm.close_value) AS small_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value < 1000
GROUP BY sm.product;

-- 3a) How many large deals (>$10K) were lost?
SELECT 
    COUNT(*) AS lost_large_deals,
    ROUND(SUM(close_value), 2) AS total_lost_revenue
FROM fact_sales_master_clean AS sm
WHERE sm.close_value > 10000 
  AND sm.deal_stage = 'Lost';

-- AGENT PERFORMANCE
-- Do underperforming agents handle more small deals (<$1K) or large deals (>$10K)?
SELECT 
    sm.sales_agent,
    COUNT(CASE WHEN sm.close_value < 1000 THEN 1 END) AS small_deals,
    COUNT(CASE WHEN sm.close_value > 10000 THEN 1 END) AS large_deals
FROM fact_sales_master_clean AS sm
WHERE sm.sales_agent IN ('Lajuana Vencill', 'Markita Hansen', 'Gladys Colclough', 'Marty Freudenburg', 'Niesha Huffines')
GROUP BY sm.sales_agent;

-- Do underperforming agents have longer sales cycles?
SELECT 
    sm.sales_agent,
    ROUND(AVG(DATEDIFF(sm.close_date, sm.engage_date)), 2) AS avg_sales_cycle
FROM fact_sales_master_clean AS sm
WHERE sm.sales_agent IN ('Lajuana Vencill', 'Markita Hansen', 'Gladys Colclough', 'Marty Freudenburg', 'Niesha Huffines')
  AND sm.deal_stage = 'Won'
GROUP BY sm.sales_agent
ORDER BY avg_sales_cycle DESC;

-- Why does Anna Snelling have the most open deals?
SELECT 
    sm.sales_agent,
    COUNT(CASE WHEN sm.deal_stage = 'Won' THEN 1 END) AS won,
    COUNT(CASE WHEN sm.deal_stage = 'Lost' THEN 1 END) AS lost,
    ROUND(COUNT(CASE WHEN sm.deal_stage = 'Won' THEN 1 END) * 100.0 / 
          NULLIF(COUNT(*), 0), 2) AS win_rate
FROM fact_sales_master_clean AS sm
WHERE sm.sales_agent = 'Anna Snelling'
  AND sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.sales_agent;

--  ACCOUNT SECTORS / TYPES
 -- Why do Marketing, Software, and Entertainment sectors perform best?
 --  Do these sectors have higher proportions of sweet spot deals ($1K-$10K)?
 SELECT 
  sm.sector,
    CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END AS deal_size,
    COUNT(*) AS total_deals
FROM fact_sales_master_clean AS sm
WHERE sm.sector IN ('Marketing', 'Software', 'Entertainment')
GROUP BY sm.sector, deal_size
ORDER BY total_deals desc;

--  Do these sectors focus more on high-win products (GTX/GTK)?
SELECT 
    sm.sector,
    CASE
        WHEN sm.product LIKE 'GTX%' THEN 'GTX'
        WHEN sm.product LIKE 'GTK%' THEN 'GTK'
        WHEN sm.product LIKE 'MG%' THEN 'MG'
    END AS product_group,
    COUNT(*) AS total_deals
FROM fact_sales_master_clean AS sm
WHERE sm.sector IN ('Marketing', 'Software', 'Entertainment')
GROUP BY sm.sector, product_group
ORDER BY total_deals desc;

--  Are these sectors concentrated in specific regions?
SELECT 
    sm.sector,
    sm.regional_office,
    COUNT(*) AS total_deals
FROM fact_sales_master_clean AS sm
WHERE sm.sector IN ('Marketing', 'Software', 'Entertainment')
GROUP BY sm.sector, sm.regional_office
ORDER BY total_deals desc;

-- 1. Which open deals most likely to close?
SELECT 
    sales_agent,
    product,
    sector,
    regional_office,
    close_value,
    deal_stage,
    ROUND(
        (CASE WHEN product LIKE 'GTK%' THEN 0.5372
              WHEN product LIKE 'GTX%' THEN 0.4804
              ELSE 0.4781 END) * 
        (CASE WHEN sector IN ('Marketing', 'Software', 'Entertainment') THEN 1.2 ELSE 0.9 END) * 
        (CASE WHEN close_value BETWEEN 1000 AND 10000 THEN 1.5
              WHEN close_value > 10000 THEN 0.3
              ELSE 0.8 END) * 100, 2
    ) AS win_probability
FROM fact_sales_master_clean
WHERE deal_stage IN ('Prospecting', 'Engaging')
ORDER BY win_probability DESC;

-- 2. Which deals at high risk?
SELECT 
    sales_agent,
    product,
    sector,
    regional_office,
    close_value,
    deal_stage,
    ROUND(
        (CASE WHEN product LIKE 'GTK%' THEN 0.5372
              WHEN product LIKE 'GTX%' THEN 0.4804
              ELSE 0.4781 END) * 
        (CASE WHEN sector IN ('Marketing', 'Software', 'Entertainment') THEN 1.2 ELSE 0.9 END) * 
        (CASE WHEN close_value BETWEEN 1000 AND 10000 THEN 1.5
              WHEN close_value > 10000 THEN 0.3
              ELSE 0.8 END) * 100, 2
    ) AS win_probability
FROM fact_sales_master_clean
WHERE deal_stage IN ('Prospecting', 'Engaging')
HAVING win_probability < 30
ORDER BY win_probability ASC;

-- 3. Estimated next quarter revenue
SELECT 
    ROUND(
        (SELECT AVG(close_value) FROM fact_sales_master_clean WHERE deal_stage = 'Won') * 
        COUNT(opportunity_id) * 0.4816, 2
    ) AS estimated_revenue
FROM fact_sales_master_clean
WHERE deal_stage IN ('Prospecting', 'Engaging');


-- 5. Regions growth/decline
SELECT 
    regional_office,
    QUARTER(close_date) AS quarter,
    ROUND(COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*), 2) AS win_rate
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won', 'Lost') AND YEAR(close_date) = 2017
GROUP BY regional_office, QUARTER(close_date)
ORDER BY regional_office, quarter;

-- 6. Agents hit targets?
SELECT 
    sales_agent,
    ROUND(COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*), 2) AS win_rate,
    CASE 
        WHEN COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*) >= 50 THEN 'On Track'
        WHEN COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*) >= 45 THEN 'Needs Improvement'
        ELSE 'At Risk'
    END AS status
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won', 'Lost')
GROUP BY sales_agent
HAVING COUNT(*) >= 10
ORDER BY win_rate DESC;

-- 7. Early warning signs
SELECT 
    regional_office,
    QUARTER(close_date) AS quarter,
    ROUND(COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*), 2) AS win_rate
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won', 'Lost') AND YEAR(close_date) = 2017
GROUP BY regional_office, QUARTER(close_date)
ORDER BY regional_office, quarter;

-- 8. Products at risk
SELECT 
    CASE 
        WHEN product LIKE 'GTX%' THEN 'GTX'
        WHEN product LIKE 'GTK%' THEN 'GTK'
        ELSE 'MG'
    END AS product_group,
    ROUND(COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*), 2) AS win_rate,
    CASE 
        WHEN COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*) < 45 THEN 'At Risk'
        ELSE 'Stable'
    END AS status
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won', 'Lost')
GROUP BY product_group;


