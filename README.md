# Customer Cohorts, Retention & RFM Segmentation in SQL

> Do customers come back after their first purchase, and who are the most valuable, loyal or at-risk customers? Answered with CTE chains, window functions and `NTILE` scoring.

**Stack:** PostgreSQL · SQL (CTEs, window functions, `NTILE`, date arithmetic, `CASE`)
**Data:** the synthetic retail dataset from Project 1 (50 customers, 400 orders). No real or client data.

---

## 1. The problem

Marketing needs to know two things:

1. **Retention:** of the customers who first bought in a given month, what share is still buying 1, 2, 3… months later?
2. **Value segments:** which customers are the best, which are drifting away, and which are worth winning back?

## 2. Method

### Cohort retention
- **Cohort month** = the month of a customer's first completed order.
- **Month number** = how many months after the cohort month a purchase happened (0 = the first month).
- **Retention %** = active customers in month N ÷ customers in month 0.

### RFM scoring
Each customer is scored from 1 to 5 on three measures using `NTILE(5)`:

| Letter | Measure | Meaning of a high score |
|---|---|---|
| R | Recency: date of last order | Bought recently |
| F | Frequency: number of completed orders | Buys often |
| M | Monetary: total spend | Spends a lot |

Segment rules (in order):

| Segment | Rule |
|---|---|
| Champions | R ≥ 4 and F ≥ 4 |
| Recent customers | R ≥ 4 |
| Loyal | F ≥ 4 |
| At risk – high value | R ≤ 2 and M ≥ 4 |
| Lapsing | R ≤ 2 |
| Regular | everyone else |

## 3. Questions and techniques

| # | Question | Techniques |
|---|---|---|
| 3.1 | Monthly cohort retention | chained CTEs, date arithmetic, `FIRST_VALUE() OVER` |
| 3.2 | RFM scores and segments (view) | CTE, `NTILE`, `CASE`, `CREATE VIEW` |
| 3.3 | Segment summary and revenue share | `GROUP BY`, `SUM(SUM()) OVER ()` |
| 3.4 | Repeat-purchase rate | `COUNT(*) FILTER (WHERE ...)` |

## 4. Results (on the generated dataset)

| Segment | Customers | Avg spend | Share of revenue |
|---|---|---|---|
| Recent customers | 13 | 50,789 | 33.58% |
| Loyal | 13 | 42,834 | 28.32% |
| At risk – high value | 5 | 57,053 | 14.51% |
| Lapsing | 6 | 34,833 | 10.63% |
| Champions | 5 | 33,225 | 8.45% |
| Regular | 3 | 29,525 | 4.51% |

Example retention row for the January 2025 cohort (20 customers): month 1 = 35%, month 2 = 55%, month 3 = 70%.

![Data_Model](docs/Data_model.png)
![Segment Summary](docs/Segment_summary.png)
![Monthly Cohort Retention](docs/Monthly_cohort_retention.png)

> **Important caveat:** the data is generated, and every customer places many orders, so the repeat-purchase rate comes out at 100% and the retention curve looks unrealistic. Real retail data is far lower and messier. The value of this project is the method. Re-run it on a real public dataset (for example the Online Retail dataset on Kaggle) before drawing any business conclusion.

## 5. Repository contents

```
sql/
  01_Setup_schema_and_data.sql
  02_Analysis_queries.sql
docs/
  Data_model.png
  Monthly_cohort_retention.png
  Segment_summary.png
```

## 6. How to run it

1. Run the setup script from Project 1 so the `retail` schema exists (or point the queries at your own orders table).
2. Run `sql/01_cohort_retention.sql` for the retention table.
3. Run `sql/02_rfm_view.sql` to create the `vw_rfm` view, then `sql/03_segment_summary.sql`.

## 7. Design notes

- **Completed orders only** count towards cohorts and RFM. Cancelled orders are excluded.
- `NTILE(5)` splits customers into five equal-size groups, so segments are *relative* to this customer base, not absolute.
- The retention query avoids `age()` and `::` casts in its portable version so it also works as T-SQL (see the T-SQL note below).

## 8. Limitations and next steps

- `NTILE` scoring is simple. A production model might use fixed thresholds or business-agreed score bands.
- A customer's first purchase month can be affected by the data window (customers who bought before the dataset starts look "new").
- T-SQL version: `DATEFROMPARTS` instead of `date_trunc`, `DATEDIFF(month, …)` for month number, and `SUM(CASE …)` instead of `FILTER`.
- Next step: load the segments into Power BI with a retention heatmap, a segment treemap and a top-customers table.

## 9. What I learned

This project showed me how NTILE can turn recency, frequency and spend into simple 1-5 scores that group customers into segments like Champions or At risk. I also realised the scores are relative to this customer base, so the segments would change with a different dataset. The generated data gave a 100% repeat rate, which reminded me to check results for realism instead of trusting them.>

## 10. About

Built by Aditya Jain · [<LinkedIn link>](https://www.linkedin.com/in/aditya-jain-50512b173/)
