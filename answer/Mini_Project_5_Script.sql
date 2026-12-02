PRAGMA foreign_keys = ON;

DROP TABLE IF EXISTS stg_superstore;
CREATE TABLE stg_superstore (
    Row_ID INTEGER, Order_ID TEXT, Order_Date TEXT, Ship_Date TEXT, Ship_Mode TEXT,
    Customer_ID TEXT, Customer_Name TEXT, Segment TEXT, Country TEXT, City TEXT,
    State TEXT, Postal_Code TEXT, Region TEXT, Product_ID TEXT, Category TEXT,
    Sub_Category TEXT, Product_Name TEXT, Sales REAL, Quantity INTEGER,
    Discount REAL, Profit REAL
);

DROP TABLE IF EXISTS fact_sales;
DROP TABLE IF EXISTS dim_order;
DROP TABLE IF EXISTS dim_product;
DROP TABLE IF EXISTS dim_subcategory;
DROP TABLE IF EXISTS dim_category;
DROP TABLE IF EXISTS dim_customer;
DROP TABLE IF EXISTS dim_location;
DROP TABLE IF EXISTS dim_ship_mode;

CREATE TABLE dim_category (
    category_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    category_name TEXT NOT NULL UNIQUE
);
CREATE TABLE dim_subcategory (
    subcategory_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    subcategory_name TEXT NOT NULL,
    category_id      INTEGER NOT NULL,
    UNIQUE (subcategory_name, category_id),
    FOREIGN KEY (category_id) REFERENCES dim_category(category_id)
);
CREATE TABLE dim_product (
    product_id     TEXT PRIMARY KEY,
    product_name   TEXT NOT NULL,
    subcategory_id INTEGER NOT NULL,
    FOREIGN KEY (subcategory_id) REFERENCES dim_subcategory(subcategory_id)
);
CREATE TABLE dim_customer (
    customer_id   TEXT PRIMARY KEY,
    customer_name TEXT NOT NULL,
    segment       TEXT NOT NULL
);
CREATE TABLE dim_location (
    postal_code TEXT PRIMARY KEY,
    city        TEXT NOT NULL,
    state       TEXT NOT NULL,
    region      TEXT NOT NULL,
    country     TEXT NOT NULL
);
CREATE TABLE dim_ship_mode (
    ship_mode_id   INTEGER PRIMARY KEY AUTOINCREMENT,
    ship_mode_name TEXT NOT NULL UNIQUE
);
CREATE TABLE dim_order (
    order_id     TEXT PRIMARY KEY,
    order_date   DATE NOT NULL,
    ship_date    DATE NOT NULL,
    customer_id  TEXT NOT NULL,
    postal_code  TEXT NOT NULL,
    ship_mode_id INTEGER NOT NULL,
    FOREIGN KEY (customer_id)  REFERENCES dim_customer(customer_id),
    FOREIGN KEY (postal_code)  REFERENCES dim_location(postal_code),
    FOREIGN KEY (ship_mode_id) REFERENCES dim_ship_mode(ship_mode_id)
);
CREATE TABLE fact_sales (
    row_id     INTEGER PRIMARY KEY,
    order_id   TEXT NOT NULL,
    product_id TEXT NOT NULL,
    sales      REAL NOT NULL,
    quantity   INTEGER NOT NULL,
    discount   REAL NOT NULL,
    profit     REAL NOT NULL,
    FOREIGN KEY (order_id)   REFERENCES dim_order(order_id),
    FOREIGN KEY (product_id) REFERENCES dim_product(product_id)
);

INSERT INTO dim_category (category_name)
SELECT DISTINCT Category FROM stg_superstore ORDER BY Category;

INSERT INTO dim_subcategory (subcategory_name, category_id)
SELECT DISTINCT s.Sub_Category, c.category_id
FROM stg_superstore s JOIN dim_category c ON c.category_name = s.Category
ORDER BY c.category_id, s.Sub_Category;

INSERT INTO dim_product (product_id, product_name, subcategory_id)
SELECT s.Product_ID, MIN(s.Product_Name), MIN(sc.subcategory_id)
FROM stg_superstore s
JOIN dim_category c      ON c.category_name = s.Category
JOIN dim_subcategory sc  ON sc.subcategory_name = s.Sub_Category AND sc.category_id = c.category_id
GROUP BY s.Product_ID;

INSERT INTO dim_customer (customer_id, customer_name, segment)
SELECT DISTINCT Customer_ID, Customer_Name, Segment FROM stg_superstore;

INSERT INTO dim_location (postal_code, city, state, region, country)
SELECT DISTINCT Postal_Code, City, State, Region, Country FROM stg_superstore;

INSERT INTO dim_ship_mode (ship_mode_name)
SELECT DISTINCT Ship_Mode FROM stg_superstore ORDER BY Ship_Mode;

INSERT INTO dim_order (order_id, order_date, ship_date, customer_id, postal_code, ship_mode_id)
SELECT DISTINCT
    s.Order_ID,
    printf('%s-%02d-%02d', substr(s.Order_Date, length(s.Order_Date)-3),
           CAST(substr(s.Order_Date, 1, instr(s.Order_Date,'/')-1) AS INTEGER),
           CAST(substr(substr(s.Order_Date, instr(s.Order_Date,'/')+1), 1,
                       instr(substr(s.Order_Date, instr(s.Order_Date,'/')+1),'/')-1) AS INTEGER)),
    printf('%s-%02d-%02d', substr(s.Ship_Date, length(s.Ship_Date)-3),
           CAST(substr(s.Ship_Date, 1, instr(s.Ship_Date,'/')-1) AS INTEGER),
           CAST(substr(substr(s.Ship_Date, instr(s.Ship_Date,'/')+1), 1,
                       instr(substr(s.Ship_Date, instr(s.Ship_Date,'/')+1),'/')-1) AS INTEGER)),
    s.Customer_ID, s.Postal_Code, m.ship_mode_id
FROM stg_superstore s JOIN dim_ship_mode m ON m.ship_mode_name = s.Ship_Mode;

INSERT INTO fact_sales (row_id, order_id, product_id, sales, quantity, discount, profit)
SELECT Row_ID, Order_ID, Product_ID, Sales, Quantity, Discount, Profit FROM stg_superstore;

SELECT (SELECT COUNT(*) FROM stg_superstore) AS staging_rows, (SELECT COUNT(*) FROM fact_sales) AS fact_rows;
SELECT (SELECT COUNT(*) FROM fact_sales f LEFT JOIN dim_order o ON o.order_id=f.order_id WHERE o.order_id IS NULL) AS orphan_orders,
       (SELECT COUNT(*) FROM fact_sales f LEFT JOIN dim_product p ON p.product_id=f.product_id WHERE p.product_id IS NULL) AS orphan_products,
       (SELECT COUNT(*) FROM dim_order o LEFT JOIN dim_customer c ON c.customer_id=o.customer_id WHERE c.customer_id IS NULL) AS orphan_customers;
SELECT ROUND((SELECT SUM(Sales) FROM stg_superstore),2) AS raw_sales, ROUND((SELECT SUM(sales) FROM fact_sales),2) AS fact_sales,
       ROUND((SELECT SUM(Profit) FROM stg_superstore),2) AS raw_profit, ROUND((SELECT SUM(profit) FROM fact_sales),2) AS fact_profit;
SELECT l.state, ROUND(SUM(f.sales),2) AS total_sales, ROUND(SUM(f.profit),2) AS total_profit,
       ROUND(100.0*SUM(f.profit)/SUM(f.sales),2) AS profit_margin_pct
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id JOIN dim_location l ON l.postal_code=o.postal_code
GROUP BY l.state ORDER BY total_sales DESC;
SELECT c.category_name, COUNT(*) AS order_lines, ROUND(AVG(f.profit),2) AS avg_profit, ROUND(SUM(f.sales),2) AS total_sales
FROM fact_sales f JOIN dim_product p ON p.product_id=f.product_id
JOIN dim_subcategory sc ON sc.subcategory_id=p.subcategory_id JOIN dim_category c ON c.category_id=sc.category_id
GROUP BY c.category_name ORDER BY avg_profit DESC;
SELECT l.city, l.state, ROUND(SUM(f.profit),2) AS total_profit, ROUND(SUM(f.sales),2) AS total_sales
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id JOIN dim_location l ON l.postal_code=o.postal_code
GROUP BY l.city, l.state ORDER BY total_profit DESC LIMIT 10;
SELECT cu.segment, COUNT(DISTINCT cu.customer_id) AS customers, COUNT(DISTINCT o.order_id) AS orders,
       ROUND(SUM(f.sales),2) AS total_sales, ROUND(SUM(f.profit),2) AS total_profit,
       ROUND(100.0*SUM(f.profit)/SUM(f.sales),2) AS profit_margin_pct
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id JOIN dim_customer cu ON cu.customer_id=o.customer_id
GROUP BY cu.segment ORDER BY total_sales DESC;
SELECT substr(o.order_date,1,7) AS month, ROUND(SUM(f.sales),2) AS monthly_sales, ROUND(SUM(f.profit),2) AS monthly_profit
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id GROUP BY month ORDER BY month;
SELECT c.category_name, ROUND(100*AVG(f.discount),2) AS avg_discount_pct, ROUND(SUM(f.profit),2) AS total_profit
FROM fact_sales f JOIN dim_product p ON p.product_id=f.product_id
JOIN dim_subcategory sc ON sc.subcategory_id=p.subcategory_id JOIN dim_category c ON c.category_id=sc.category_id
GROUP BY c.category_name ORDER BY avg_discount_pct DESC;
SELECT l.state, ROUND(SUM(f.sales),2) AS total_sales, ROUND(SUM(f.profit),2) AS total_profit
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id JOIN dim_location l ON l.postal_code=o.postal_code
GROUP BY l.state HAVING SUM(f.profit) < 0 ORDER BY total_profit;
SELECT substr(o.order_date,1,4) AS year, ROUND(SUM(f.sales),2) AS sales, ROUND(SUM(f.profit),2) AS profit, COUNT(DISTINCT o.order_id) AS orders
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id GROUP BY year ORDER BY year;
SELECT m.ship_mode_name, COUNT(*) AS orders, ROUND(AVG(julianday(o.ship_date)-julianday(o.order_date)),2) AS avg_days_to_ship,
       MAX(julianday(o.ship_date)-julianday(o.order_date)) AS max_days
FROM dim_order o JOIN dim_ship_mode m ON m.ship_mode_id=o.ship_mode_id GROUP BY m.ship_mode_name ORDER BY avg_days_to_ship;
SELECT CASE WHEN f.discount=0 THEN '0% (none)' WHEN f.discount<=0.2 THEN '1-20%' WHEN f.discount<=0.4 THEN '21-40%' ELSE 'Over 40%' END AS discount_band,
       COUNT(*) AS order_lines, ROUND(SUM(f.sales),2) AS total_sales, ROUND(SUM(f.profit),2) AS total_profit,
       ROUND(100.0*SUM(f.profit)/SUM(f.sales),2) AS margin_pct
FROM fact_sales f GROUP BY discount_band ORDER BY MIN(f.discount);
SELECT cu.customer_name, cu.segment, ROUND(SUM(f.sales),2) AS total_sales, ROUND(SUM(f.profit),2) AS total_profit
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id JOIN dim_customer cu ON cu.customer_id=o.customer_id
GROUP BY cu.customer_id ORDER BY total_sales DESC LIMIT 10;
SELECT sc.subcategory_name, c.category_name, ROUND(SUM(f.sales),2) AS total_sales, ROUND(SUM(f.profit),2) AS total_profit,
       ROUND(100.0*SUM(f.profit)/SUM(f.sales),2) AS margin_pct
FROM fact_sales f JOIN dim_product p ON p.product_id=f.product_id
JOIN dim_subcategory sc ON sc.subcategory_id=p.subcategory_id JOIN dim_category c ON c.category_id=sc.category_id
GROUP BY sc.subcategory_id ORDER BY total_profit DESC;

SELECT p.product_name, ROUND(SUM(f.profit),2) AS total_profit,
       CASE WHEN SUM(f.profit) >= 500 THEN 'High Profit' WHEN SUM(f.profit) >= 100 THEN 'Medium Profit'
            WHEN SUM(f.profit) >= 0 THEN 'Low Profit' ELSE 'Loss' END AS profit_class
FROM fact_sales f JOIN dim_product p ON p.product_id=f.product_id
GROUP BY p.product_id ORDER BY total_profit DESC;
SELECT profit_class, COUNT(*) AS products, ROUND(SUM(total_profit),2) AS class_profit FROM (
  SELECT p.product_id, SUM(f.profit) AS total_profit,
         CASE WHEN SUM(f.profit) >= 500 THEN 'High Profit' WHEN SUM(f.profit) >= 100 THEN 'Medium Profit'
              WHEN SUM(f.profit) >= 0 THEN 'Low Profit' ELSE 'Loss' END AS profit_class
  FROM fact_sales f JOIN dim_product p ON p.product_id=f.product_id GROUP BY p.product_id) t
GROUP BY profit_class ORDER BY class_profit DESC;
SELECT l.state, ROUND(SUM(f.sales),2) AS total_sales,
       CASE WHEN SUM(f.sales) >= 40000 THEN 'Top Performer' WHEN SUM(f.sales) >= 15000 THEN 'Average Performer' ELSE 'Low Performer' END AS sales_tier
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id JOIN dim_location l ON l.postal_code=o.postal_code
GROUP BY l.state ORDER BY total_sales DESC;
SELECT p.product_name, ROUND(SUM(f.profit),2) AS total_profit
FROM fact_sales f JOIN dim_product p ON p.product_id=f.product_id GROUP BY p.product_id
HAVING SUM(f.profit) > (SELECT AVG(pt) FROM (SELECT SUM(profit) AS pt FROM fact_sales GROUP BY product_id))
ORDER BY total_profit DESC LIMIT 15;
SELECT l.state, ROUND(SUM(f.sales),2) AS total_sales
FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id JOIN dim_location l ON l.postal_code=o.postal_code
GROUP BY l.state
HAVING SUM(f.sales) < (SELECT AVG(st) FROM (
    SELECT SUM(f2.sales) AS st FROM fact_sales f2 JOIN dim_order o2 ON o2.order_id=f2.order_id
    JOIN dim_location l2 ON l2.postal_code=o2.postal_code GROUP BY l2.state))
ORDER BY total_sales;
SELECT order_id, ROUND(SUM(sales),2) AS order_value FROM fact_sales GROUP BY order_id
HAVING SUM(sales) > (SELECT AVG(ov) FROM (SELECT SUM(sales) AS ov FROM fact_sales GROUP BY order_id))
ORDER BY order_value DESC LIMIT 10;

SELECT ROUND(SUM(sales),2) AS total_sales, ROUND(SUM(profit),2) AS total_profit,
       ROUND(100.0*SUM(profit)/SUM(sales),2) AS profit_margin_pct, ROUND(AVG(profit),2) AS avg_profit_per_line,
       ROUND(MAX(sales),2) AS max_single_sale, ROUND(100*AVG(discount),2) AS avg_discount_pct,
       COUNT(DISTINCT order_id) AS total_orders, SUM(quantity) AS units_sold,
       ROUND(SUM(sales)/COUNT(DISTINCT order_id),2) AS avg_order_value
FROM fact_sales;
SELECT month, monthly_sales,
       ROUND(100.0*(monthly_sales - LAG(monthly_sales) OVER (ORDER BY month)) / LAG(monthly_sales) OVER (ORDER BY month),2) AS mom_growth_pct
FROM (SELECT substr(o.order_date,1,7) AS month, ROUND(SUM(f.sales),2) AS monthly_sales
      FROM fact_sales f JOIN dim_order o ON o.order_id=f.order_id GROUP BY month)
ORDER BY month;
SELECT ROUND(100.0*SUM(sales/(1-discount)*discount)/SUM(sales/(1-discount)),2) AS discount_pct_of_list_sales FROM fact_sales;
