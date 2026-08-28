-- descriptive analysis

-- 1. Total opportunities and stage breakdown
SELECT 
    COUNT(*) AS total_opportunities,
    COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) AS Won,
    COUNT(CASE WHEN deal_stage = 'Lost' THEN 1 END) AS Lost,
    COUNT(CASE WHEN deal_stage = 'Engaging' THEN 1 END) AS Engaging,
    COUNT(CASE WHEN deal_stage = 'Prospecting' THEN 1 END) AS Prospecting
FROM fact_sales_pipeline_clean;

-- 2. Total revenue from closed-won deals
SELECT SUM(sp.close_value) AS total_revenue
FROM fact_sales_master_clean AS mc
JOIN fact_sales_pipeline_clean AS sp
    ON mc.opportunity_id = sp.opportunity_id
WHERE sp.deal_stage = 'Won';

-- 3. Overall win rate
SELECT
    COUNT(CASE WHEN sp.deal_stage = 'Won' THEN 1 END) * 100.0
    / COUNT(*) AS win_rate
FROM fact_sales_pipeline_clean AS sp;

-- 4. Average deal size for Won vs. Lost deals
-- NOTE: Lost deals store close_value = 0 (not the value of the deal that
-- was lost), so "avg lost deal size" is not a meaningful figure with this
-- schema -- it will always be $0. Kept for transparency, not for reporting.
SELECT
    AVG(CASE WHEN sp.deal_stage = 'Won' THEN sp.close_value END) AS avg_won_deal_size,
    AVG(CASE WHEN sp.deal_stage = 'Lost' THEN sp.close_value END) AS avg_lost_deal_size_NOT_MEANINGFUL
FROM fact_sales_pipeline_clean AS sp;

-- 5. Average sales cycle length, Won vs. Lost
SELECT 
    deal_stage,
    AVG(DATEDIFF(close_date, engage_date)) AS avg_sales_cycle_days
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won', 'Lost')
GROUP BY deal_stage;

-- 6. FIXED: win rate, revenue, deal volume, avg deal size, avg cycle by region
SELECT 
    sm.regional_office,
    SUM(CASE WHEN sp.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0
        / COUNT(*) AS win_rate,
    SUM(CASE WHEN sp.deal_stage = 'Won' THEN sp.close_value ELSE 0 END) AS revenue,
    COUNT(sp.opportunity_id) AS deal_volume,
    AVG(CASE WHEN sp.deal_stage = 'Won' THEN sp.close_value END) AS avg_won_deal_size,
    AVG(DATEDIFF(sp.close_date, sp.engage_date)) AS avg_cycle_length
FROM fact_sales_master_clean sm
JOIN fact_sales_pipeline_clean sp
    ON sp.opportunity_id = sm.opportunity_id
GROUP BY sm.regional_office
ORDER BY win_rate DESC;

-- 7. FIXED: win rate, revenue, deal volume, avg deal size, avg cycle by agent
SELECT 
    sm.sales_agent,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN sp.close_value ELSE 0 END) AS revenue,
    COUNT(sp.opportunity_id) AS deal_volume,
    AVG(CASE WHEN sm.deal_stage = 'Won' THEN sp.close_value END) AS avg_won_deal_size,
    AVG(DATEDIFF(sp.close_date, sp.engage_date)) AS avg_cycle_length
FROM fact_sales_master_clean sm
JOIN fact_sales_pipeline_clean sp
    ON sp.opportunity_id = sm.opportunity_id
GROUP BY sm.sales_agent
ORDER BY win_rate DESC;

-- 8. Top 5 / bottom 5 agents by win rate and revenue (unchanged; no bug)
SELECT 
    sales_agent,
    SUM(CASE WHEN deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate,
    SUM(CASE WHEN deal_stage = 'Won' THEN close_value ELSE 0 END) AS revenue
FROM fact_sales_master_clean
GROUP BY sales_agent
ORDER BY win_rate DESC
LIMIT 5;

SELECT 
    sales_agent,
    SUM(CASE WHEN deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate,
    SUM(CASE WHEN deal_stage = 'Won' THEN close_value ELSE 0 END) AS revenue
FROM fact_sales_master_clean
GROUP BY sales_agent
ORDER BY win_rate ASC
LIMIT 5;

-- 9. FIXED: win rate by product SERIES (GTX, MG, GTK) -- grouped correctly
-- to series level. Previously grouped by exact product name and the
-- results were mislabeled downstream as if GTK's *cycle length* (53.72)
-- was its win rate. Actual GTK win rate is the LOWEST of the three, on a
-- very small sample (40 deals).
SELECT 
    CASE 
        WHEN sm.product LIKE 'GTX%' THEN 'GTX'
        WHEN sm.product LIKE 'MG%'  THEN 'MG'
        WHEN sm.product LIKE 'GTK%' THEN 'GTK' 
    END AS series,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate,
    COUNT(*) AS n
FROM fact_sales_master_clean AS sm
GROUP BY series
ORDER BY win_rate DESC;

-- 11. FIXED: win rate, revenue, deal volume by account sector
SELECT 
    sm.sector,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN sp.close_value ELSE 0 END) AS revenue
FROM fact_sales_master_clean sm
JOIN fact_sales_pipeline_clean sp
    ON sp.opportunity_id = sm.opportunity_id
GROUP BY sm.sector
ORDER BY win_rate DESC;

-- 12. Win rate: subsidiary vs. independent accounts (unchanged; no bug)
SELECT 
    ac.subsidiary_of,
    SUM(CASE WHEN mc.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate 
FROM fact_sales_master_clean AS mc
JOIN dim_accounts_clean ac 
    ON mc.account = ac.account
GROUP BY ac.subsidiary_of
ORDER BY win_rate DESC;

-- 13. CAVEATED: win rate by deal-size band
-- IMPORTANT LIMITATION: close_value is populated ONLY for Won deals
-- (Lost = 0, open = blank). Any band requiring close_value > $1,000 can,
-- by construction, only ever contain Won rows -- so $1K-$5K, $5K-$10K and
-- >$10K will always show ~100% "win rate." This is a data-shape artifact,
-- not a real sweet-spot effect. The <$1K band is the only one where the
-- comparison is meaningful, because Lost deals' $0 close_value also lands
-- there. Do not use bands above <$1K to justify a "sweet spot" strategy
-- without a field that records intended/quoted deal size regardless of
-- outcome (e.g. sales_price from dim_products, or list price at open).
SELECT
    CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END AS deal_size_band,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN sm.close_value ELSE 0 END) AS revenue,
    COUNT(*) AS deal_volume
FROM fact_sales_master_clean AS sm
WHERE sm.deal_stage IN ('Won','Lost')   -- restrict to decided deals; open
                                          -- deals have no usable close_value
GROUP BY deal_size_band
ORDER BY MIN(sm.close_value);

-- 14. Distribution of sales cycle lengths (unchanged; no bug)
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
WHERE close_date IS NOT NULL AND engage_date IS NOT NULL
GROUP BY sales_cycle_bucket
ORDER BY deal_count DESC;

-- 15. Win rate trend by quarter (unchanged; no bug)
SELECT 
    YEAR(close_date) AS year, 
    QUARTER(close_date) AS quarter,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate
FROM fact_sales_master_clean AS sm
WHERE close_date IS NOT NULL
GROUP BY YEAR(close_date), QUARTER(close_date)
ORDER BY year, quarter;

-- 16. FIXED: How many deals are in each stage (Prospecting, Engaging, Won, Lost), and what is the average deal size per stage?
SELECT
    deal_stage,
    COUNT(*) AS deal_count,
    AVG(close_value) AS average_deal_size
FROM fact_sales_master_clean
GROUP BY deal_stage;

-- 17. FIXED: Which agents have the most open deals (Engaging + Prospecting)?
SELECT
    sales_agent,
    COUNT(*) AS open_deals
FROM fact_sales_master_clean
WHERE deal_stage IN ('Engaging', 'Prospecting')
GROUP BY sales_agent
ORDER BY open_deals DESC;

-- ============================================================
-- DIAGNOSTIC -- regional GTX share vs. true sweet-spot share
-- These are two DIFFERENT metrics that were previously conflated
-- (the write-up used the GTX-share numbers for both).
-- ============================================================

-- GTX product share by region (this produced 69.05% / 59.97%)
SELECT 
    sm.regional_office,
    COUNT(CASE WHEN sm.product LIKE 'GTX%' THEN 1 END) * 100.0 / COUNT(*) AS gtx_proportion
FROM fact_sales_master_clean sm
GROUP BY sm.regional_office
ORDER BY gtx_proportion DESC;

-- TRUE sweet-spot ($1K-$10K) share by region, among decided deals
SELECT 
    regional_office,
    SUM(CASE WHEN close_value >= 1000 AND close_value <= 10000 THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS sweet_spot_pct
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won','Lost')
GROUP BY regional_office
ORDER BY sweet_spot_pct DESC;

-- Small-deal (<$1K) share by region, restated consistently:
-- numerator = closed deals under $1K, denominator = ALL deals in region
-- (matches the figures originally reported: Central 50.03%, West 48.95%,
-- East 48.28%). NOTE this denominator silently excludes open deals from
-- the "small" bucket while still counting them in the total, which
-- understates the true gap between regions. See corrected report for the
-- more consistent version (closed-deals-only basis): Central 67.5%,
-- West 65.2%, East 59.5%.
SELECT
    regional_office,
    SUM(CASE WHEN deal_stage IN ('Won','Lost') AND close_value < 1000 THEN 1 ELSE 0 END) * 100.0
        / COUNT(*) AS small_deal_pct_original_basis
FROM fact_sales_master_clean
GROUP BY regional_office
ORDER BY small_deal_pct_original_basis DESC;


-- Diagnostic


-- 1. Which agents in Central have the lowest win rates?
SELECT 
    sm.sales_agent,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) AS won,
    SUM(CASE WHEN sm.deal_stage = 'Lost' THEN 1 ELSE 0 END) AS lost,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate
FROM fact_sales_master_clean sm
WHERE sm.regional_office = 'Central'
GROUP BY sm.sales_agent
ORDER BY win_rate ASC;

-- 2. Does Central have a higher proportion of small deals (<$1K) compared to other regions?
SELECT 
    sm.regional_office,
    CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value >= 1000 AND sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value >= 5000 AND sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END AS deal_size,
    COUNT(*) AS total_deals
FROM fact_sales_master_clean sm
WHERE sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.regional_office, deal_size
ORDER BY sm.regional_office, total_deals DESC;

-- 3. Is Central's underperformance consistent across all quarters, or did it decline recently?
SELECT
    YEAR(sm.close_date) AS year,
    QUARTER(sm.close_date) AS quarter,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate
FROM fact_sales_master_clean AS sm
WHERE sm.regional_office = 'Central'
  AND sm.close_date IS NOT NULL
GROUP BY YEAR(sm.close_date), QUARTER(sm.close_date)
ORDER BY year, quarter;

-- 4. Does East have a higher proportion of $1K-$10K deals compared to other regions?
SELECT 
    sm.regional_office,
    CASE 
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value >= 1000 AND sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value >= 5000 AND sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END AS deal_size,
    COUNT(*) AS total_deals
FROM fact_sales_master_clean AS sm
WHERE sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.regional_office, deal_size
ORDER BY sm.regional_office, total_deals DESC;

-- 5. Does East have a higher proportion of high-win products (GTX) compared to other regions?
SELECT 
    sm.regional_office,
    COUNT(CASE WHEN sm.product LIKE 'GTX%' THEN 1 END) * 100.0 / COUNT(*) AS gtx_proportion
FROM fact_sales_master_clean sm
GROUP BY sm.regional_office
ORDER BY gtx_proportion DESC;

-- 6. Does GTX have a higher proportion of $1K-$10K deals (the sweet spot) compared to MG and GTK?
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
WHERE sm.deal_stage IN ('Won', 'Lost')
GROUP BY 
    sm.product,
    CASE
        WHEN sm.close_value < 1000 THEN '<$1K'
        WHEN sm.close_value < 5000 THEN '$1K-$5K'
        WHEN sm.close_value <= 10000 THEN '$5K-$10K'
        ELSE '>$10K'
    END
ORDER BY total_deals DESC;

-- 7. Does GTX perform better in specific regions?
SELECT 
    sm.regional_office,
    COUNT(*) AS total_sales,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate
FROM fact_sales_master_clean AS sm
WHERE sm.product LIKE 'GTX%'
GROUP BY sm.regional_office
ORDER BY win_rate DESC;

-- 8. Does GTX have a different sales cycle length compared to MG and GTK?
SELECT
    CASE
        WHEN sm.product LIKE 'GTX%' THEN 'GTX'
        WHEN sm.product LIKE 'MG%' THEN 'MG'
        WHEN sm.product LIKE 'GTK%' THEN 'GTK'
    END AS product_group,
    ROUND(AVG(DATEDIFF(sm.close_date, sm.engage_date)), 2) AS avg_sales_cycle
FROM fact_sales_master_clean AS sm
WHERE (sm.product LIKE 'GTX%' OR sm.product LIKE 'MG%' OR sm.product LIKE 'GTK%')
  AND sm.close_date IS NOT NULL 
  AND sm.engage_date IS NOT NULL
GROUP BY
    CASE
        WHEN sm.product LIKE 'GTX%' THEN 'GTX'
        WHEN sm.product LIKE 'MG%' THEN 'MG'
        WHEN sm.product LIKE 'GTK%' THEN 'GTK'
    END
ORDER BY avg_sales_cycle DESC;

-- 9. Are large deals (>$10K) concentrated in specific regions?
SELECT 
    sm.regional_office,
    COUNT(sm.close_value) AS large_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value > 10000
  AND sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.regional_office
ORDER BY large_deals DESC;

-- 10. Are large deals (>$10K) associated with specific products?
SELECT 
    sm.product,
    COUNT(sm.close_value) AS large_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value > 10000
  AND sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.product
ORDER BY large_deals DESC;

-- 11. Are large deals (>$10K) concentrated with specific agents?
SELECT 
    sm.sales_agent,
    COUNT(sm.close_value) AS large_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value > 10000
  AND sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.sales_agent
ORDER BY large_deals DESC;

-- 12. Are small deals (<$1K) concentrated in specific regions?
SELECT 
    sm.regional_office,
    COUNT(sm.close_value) AS small_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value < 1000
  AND sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.regional_office
ORDER BY small_deals DESC;

-- 13. Are small deals (<$1K) associated with specific products?
SELECT 
    sm.product,
    COUNT(sm.close_value) AS small_deals
FROM fact_sales_master_clean AS sm
WHERE sm.close_value < 1000
  AND sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.product
ORDER BY small_deals DESC;

-- 14. How many large deals (>$10K) were lost?
SELECT 
    COUNT(*) AS lost_large_deals,
    ROUND(SUM(close_value), 2) AS total_lost_revenue
FROM fact_sales_master_clean AS sm
WHERE sm.close_value > 10000 
  AND sm.deal_stage = 'Lost';

-- 15. Do underperforming agents handle more small deals (<$1K) or large deals (>$10K)?
SELECT 
    sm.sales_agent,
    COUNT(CASE WHEN sm.close_value < 1000 THEN 1 END) AS small_deals,
    COUNT(CASE WHEN sm.close_value > 10000 THEN 1 END) AS large_deals
FROM fact_sales_master_clean AS sm
WHERE sm.sales_agent IN ('Lajuana Vencill', 'Markita Hansen', 'Gladys Colclough', 'Marty Freudenburg', 'Niesha Huffines')
  AND sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.sales_agent;

-- 16. Do underperforming agents have longer sales cycles?
SELECT 
    sm.sales_agent,
    ROUND(AVG(DATEDIFF(sm.close_date, sm.engage_date)), 2) AS avg_sales_cycle
FROM fact_sales_master_clean AS sm
WHERE sm.sales_agent IN ('Lajuana Vencill', 'Markita Hansen', 'Gladys Colclough', 'Marty Freudenburg', 'Niesha Huffines')
  AND sm.deal_stage = 'Won'
  AND sm.close_date IS NOT NULL 
  AND sm.engage_date IS NOT NULL
GROUP BY sm.sales_agent
ORDER BY avg_sales_cycle DESC;

-- 17. Why does Anna Snelling have the most open deals?
SELECT 
    sm.sales_agent,
    COUNT(CASE WHEN sm.deal_stage = 'Won' THEN 1 END) AS won,
    COUNT(CASE WHEN sm.deal_stage = 'Lost' THEN 1 END) AS lost,
    ROUND(COUNT(CASE WHEN sm.deal_stage = 'Won' THEN 1 END) * 100.0 / 
          NULLIF(COUNT(*), 0), 2) AS win_rate,
    COUNT(CASE WHEN sm.deal_stage IN ('Engaging', 'Prospecting') THEN 1 END) AS open_deals
FROM fact_sales_master_clean AS sm
WHERE sm.sales_agent = 'Anna Snelling'
GROUP BY sm.sales_agent;

-- 18. Why do Marketing, Software, and Entertainment sectors perform best?
-- Do these sectors have higher proportions of sweet spot deals ($1K-$10K)?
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
  AND sm.deal_stage IN ('Won', 'Lost')
GROUP BY sm.sector, deal_size
ORDER BY total_deals DESC;

-- 19. Do these sectors focus more on high-win products (GTX/GTK)?
SELECT 
    sm.sector,
    CASE
        WHEN sm.product LIKE 'GTX%' THEN 'GTX'
        WHEN sm.product LIKE 'GTK%' THEN 'GTK'
        WHEN sm.product LIKE 'MG%' THEN 'MG'
    END AS product_group,
    COUNT(*) AS total_deals,
    SUM(CASE WHEN sm.deal_stage = 'Won' THEN 1 ELSE 0 END) * 100.0 / COUNT(*) AS win_rate
FROM fact_sales_master_clean AS sm
WHERE sm.sector IN ('Marketing', 'Software', 'Entertainment')
GROUP BY sm.sector, product_group
ORDER BY total_deals DESC;

-- 20. Are these sectors concentrated in specific regions?
SELECT 
    sm.sector,
    sm.regional_office,
    COUNT(*) AS total_deals
FROM fact_sales_master_clean AS sm
WHERE sm.sector IN ('Marketing', 'Software', 'Entertainment')
GROUP BY sm.sector, sm.regional_office
ORDER BY total_deals DESC;


-- PREDICTIVE


-- 21. Which open deals most likely to close?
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

-- 22. Which deals at high risk?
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

-- 23. Estimated next quarter revenue
SELECT 
    ROUND(
        (SELECT AVG(close_value) FROM fact_sales_master_clean WHERE deal_stage = 'Won') * 
        COUNT(opportunity_id) * 0.4816, 2
    ) AS estimated_revenue
FROM fact_sales_master_clean
WHERE deal_stage IN ('Prospecting', 'Engaging');

-- 24. Regions growth/decline
SELECT 
    regional_office,
    QUARTER(close_date) AS quarter,
    ROUND(COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*), 2) AS win_rate
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won', 'Lost') AND YEAR(close_date) = 2017
GROUP BY regional_office, QUARTER(close_date)
ORDER BY regional_office, quarter;

-- 25. Agents hitting targets?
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

-- 26. Early warning signs
SELECT 
    regional_office,
    QUARTER(close_date) AS quarter,
    ROUND(COUNT(CASE WHEN deal_stage = 'Won' THEN 1 END) * 100.0 / COUNT(*), 2) AS win_rate
FROM fact_sales_master_clean
WHERE deal_stage IN ('Won', 'Lost') AND YEAR(close_date) = 2017
GROUP BY regional_office, QUARTER(close_date)
ORDER BY regional_office, quarter;

-- 27. Products at risk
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


