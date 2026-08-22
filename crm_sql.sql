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

ORDER BY MIN(sm.close_value);
    
    
    



