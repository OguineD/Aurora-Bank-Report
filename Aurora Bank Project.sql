-- Create Database--
Create database AuroraBank;

use AuroraBank;

-----Understanding Customer Profiles-------------------
select * from dbo.users_data;
select * from dbo.cards_data;
select * from dbo.transactions_data;

select * from dbo.mcc_codes;

------Data cleaning---------------------------------
----Clean the Users table------
select * from dbo.users_data; --- Table is good to go

----Clean cards table----------------------------------------
select * from dbo.cards_data;
ALTER TABLE dbo.cards_data
DROP COLUMN column13;

ALTER TABLE dbo.cards_data
DROP COLUMN column14;

----- Clean transactions table-----------------------
select * from dbo.transactions_data;----good for use

-----Customer Profiling & Segmentation------------------------------------
----Demographic Overview-------------------------------
-- Age & Gender Distribution 

SELECT gender, COUNT(*) AS num_users, AVG(current_age) AS avg_age
FROM users_data
GROUP BY gender;

-- Age Group Segmentation
SELECT id,
CASE
         WHEN current_age < 25 THEN 'Under 25'
         WHEN current_age BETWEEN 25 AND 40 THEN '25-40'
         WHEN current_age BETWEEN 41 AND 60 THEN '41-60'
         ELSE '60+'
       END AS age_group
       from dbo.users_data;
       
----Financial Health Analysis------------------
-- Average Credit Score by Income Group------------
select * from dbo.users_data;
SELECT CASE
         WHEN yearly_income < 30000 THEN 'Low Income'
         WHEN yearly_income BETWEEN 30000 AND 70000 THEN 'Middle Income'
         ELSE 'High Income'
       END AS income_group,
CASE
         WHEN credit_score < 600 THEN 'Low credit_score'
         WHEN credit_score BETWEEN 600 AND 700 THEN 'Middle credit_score'
         ELSE 'High credit_score'
       END AS credit_group     
From dbo.users_data
Group by income_group, credit_group; ----not completed

-- Debt-to-Income Ratio (DTI)
SELECT id,
       yearly_income,
       total_debt,
       ROUND(total_debt / NULLIF(yearly_income, 0), 2) AS debt_to_income_ratio
FROM users_data
ORDER BY debt_to_income_ratio DESC;

-----Usage behaviour--------------------------------------------------
-- Average Number of Cards per User
SELECT AVG(num_credit_cards) AS avg_cards_per_user
FROM users_data;

-- Card Distribution by Brand and Type
SELECT card_brand, card_type, COUNT(*) AS total_cards
FROM cards_data
GROUP BY card_brand, card_type;

-- Relationship between Credit Limit and Credit Score
SELECT u.credit_score, AVG(c.credit_limit) AS avg_credit_limit
FROM users_data u
JOIN cards_data c ON u.id = c.client_id
GROUP BY u.credit_score
ORDER BY u.credit_score

--------------Transaction Analysis----------------------------------------------------------------
---spending trends--------------------------
-- Spending by MCC Category
SELECT m.Description AS category, SUM(t.amount) AS total_spent
FROM transactions_data t
JOIN mcc_codes m ON t.mcc = m.mcc_id
GROUP BY m.Description
ORDER BY total_spent DESC;

-- Average Transaction Value by Card Type
SELECT c.card_type, AVG(t.amount) AS avg_transaction
FROM transactions_data t
JOIN cards_data c ON t.card_id = c.id
GROUP BY c.card_type;

------------Geographic Trends--------------------------------------------
-- Total Spend by Merchant City
SELECT merchant_city, SUM(amount) AS total_spend
FROM transactions_data
GROUP BY merchant_city
ORDER BY total_spend DESC;

-- Average Transaction Errors by State
SELECT merchant_state, COUNT(errors) AS total_errors
FROM transactions_data
WHERE errors IS NOT NULL
GROUP BY merchant_state
ORDER BY total_errors DESC;

------------------CREDIT RISK DETECTION----------------------------------------------
-- Flag High Debt-to-Income Customers
SELECT id, yearly_income, total_debt,
       ROUND(total_debt / yearly_income, 2) AS dti
FROM users_data
WHERE (total_debt / yearly_income) > 0.6;

-- High-Value Transactions
SELECT *
FROM transactions_data
WHERE amount > (SELECT AVG(amount) * 3 FROM transactions_data);

-- Chip vs Non-Chip Fraud Indicator
SELECT use_chip, COUNT(errors) AS error_count, AVG(amount) AS avg_amount
FROM transactions_data
GROUP BY use_chip;

-----Part 2---------------------------------------------------------
-------Creating Views for easy visualization----------------------------------------
---Financial summary work flow------------------------------------------------------
CREATE VIEW vw_user_financial_summary AS
SELECT
    id AS user_id,
    gender,
    current_age,
    yearly_income,
    total_debt,
    credit_score,
    ROUND(total_debt / NULLIF(yearly_income, 0), 2) AS debt_to_income_ratio,
    CASE
        WHEN credit_score >= 750 THEN 'Excellent'
        WHEN credit_score BETWEEN 700 AND 749 THEN 'Good'
        WHEN credit_score BETWEEN 650 AND 699 THEN 'Fair'
        ELSE 'Poor'
    END AS credit_score_band,
    CASE
        WHEN (total_debt / NULLIF(yearly_income, 0)) > 0.6 THEN 'High Risk'
        WHEN (total_debt / NULLIF(yearly_income, 0)) BETWEEN 0.4 AND 0.6 THEN 'Medium Risk'
        ELSE 'Low Risk'
    END AS financial_risk_level
FROM dbo.users_data;

select * from vw_user_financial_summary;

-----------CARD OWNERSHIP----------------------------------
CREATE VIEW vw_card_summary AS
SELECT
    u.id AS user_id,
    u.gender,
    u.current_age,
    c.card_brand,
    c.card_type,
    COUNT(c.id) AS num_cards,
    AVG(c.credit_limit) AS avg_credit_limit,
    MAX(c.year_pin_last_changed) AS last_pin_change
FROM users_data u
LEFT JOIN cards_data c ON u.id = c.client_id
GROUP BY u.id, u.gender, u.current_age, c.card_brand, c.card_type;

Select * From vw_card_summary;

-------Transactions View-------------------------------------------------
CREATE VIEW vw_transaction_enriched AS
SELECT
    t.id AS transaction_id,
    t.date,
    t.client_id,
    t.card_id,
    t.amount,
    t.use_chip,
    t.merchant_city,
    t.merchant_state,
    m.Description AS merchant_category,
    c.card_brand,
    c.card_type,
    u.gender,
    u.yearly_income,
    u.credit_score,
    u.total_debt,
    ROUND(u.total_debt / NULLIF(u.yearly_income, 0), 2) AS debt_to_income_ratio,
    t.errors
FROM transactions_data t
JOIN users_data u ON t.client_id = u.id
JOIN cards_data c ON t.card_id = c.id
LEFT JOIN mcc_codes m ON t.mcc = m.mcc_id;

Select * From vw_transaction_enriched;

-----------Analytical Tables and Insights----------------------------------------
-----Top Spending categories--------------
CREATE VIEW vw_top_spending_category AS
SELECT top 10
    merchant_category,
    SUM(amount) AS total_spent,
    COUNT(transaction_id) AS num_transactions
FROM vw_transaction_enriched
GROUP BY merchant_category
ORDER BY total_spent DESC;

------High risk Customers----------

SELECT
    user_id,
    yearly_income,
    total_debt,
    debt_to_income_ratio,
    credit_score_band,
    financial_risk_level
FROM vw_user_financial_summary
WHERE financial_risk_level = 'High Risk'
ORDER BY debt_to_income_ratio DESC;

------High-Value Transactions (Potential Fraud------
SELECT
    transaction_id,
    client_id,
    amount,
    merchant_category,
    use_chip,
    merchant_city,
    merchant_state
FROM vw_transaction_enriched
WHERE amount > (SELECT AVG(amount) * 3 FROM vw_transaction_enriched)
ORDER BY amount DESC;

-----Transaction Error trends------------
SELECT
    merchant_state,
    COUNT(errors) AS total_errors,
    ROUND(COUNT(errors)' 'numeric / COUNT(*) * 100, 2) AS error_rate_percent
FROM vw_transaction_enriched
WHERE errors IS NOT NULL
GROUP BY merchant_state
ORDER BY total_errors DESC;

-----------Regional Spending Insights------------
SELECT
    merchant_state,
    merchant_city,
    SUM(amount) AS total_spent,
    COUNT(transaction_id) AS num_transactions,
    AVG(amount) AS avg_transaction_value
FROM vw_transaction_enriched
GROUP BY merchant_state, merchant_city
ORDER BY total_spent DESC;



