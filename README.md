# Too little power, too many infant deaths

A cross-country comparison of electricity, infant mortality, education and life expectancy, built with PostgreSQL.

**Author:** Alessio Ghelli · [github.com/alessioghelli-lab](https://github.com/alessioghelli-lab)

## Research questions

The four questions come from the course brief.

### 1. Which countries stand out for renewable energy and CO₂ emissions?

- **Renewables (2019):** Somalia (95%), Central African Republic (91%) and Uganda (90%) come first. The share includes traditional biomass (firewood, charcoal), so a high value does not necessarily mean sustainability.
- **Total CO₂:** China and the United States come first.
- **CO₂ per capita:** Qatar (36.5 t per person), Trinidad and Tobago (31.5 t) and Kuwait (23.5 t) come first.

*Queries 1A, 1B, 1C*

### 2. Which countries rank best and worst for health and education?

- **Highest life expectancy:** San Marino (85.4 years), Japan (84.2), Switzerland (83.6).
- **Lowest life expectancy:** Central African Republic (52.8 years), Lesotho (53.7), Chad (54.0).
- **University enrolment:** 3.0% in the Central African Republic against 63.2% in Japan.

*Queries 2A, 2B*

### 3. Are health, education and the economy correlated?

| Relationship | Correlation (r) |
|---|---|
| GDP per capita and life expectancy | +0.62 |
| Log of GDP per capita and life expectancy | +0.83 |
| University enrolment and life expectancy | +0.72 |
| Infant mortality and life expectancy | -0.93 |
| Access to electricity and infant mortality (167 countries) | -0.82 |
| Access to electricity and life expectancy | +0.82 |
| Access to electricity and university enrolment | +0.60 |

**Controlling for income** (partial correlation), the link between electricity and infant mortality drops from -0.82 to -0.58: it is still there, but weaker.

Correlation is not causation.

*Queries 3, 5 (premise), 7, 9*

### 4. How did these indicators change over time?

The comparison over time uses the energy data, the only dataset with a time series.

- **Access to electricity:** the cross-country average rose from 73.1% (2000) to 84.8% (2019).
- **Renewables:** the average fell from 34.5% to 31.3%. The share fell in 96 countries, rose in 72 and was unchanged in 3.

*Queries 4A, 4B*

## Where to act

- Central African Republic: infant mortality of 84.5 per 1,000 live births (about 1 child in 12).
- Chad: only 8.4% of the population has access to electricity.
- Together, the two countries have about 18.7 million people without electricity.

**Proposal:** start with these two countries, bringing reliable power to clinics and hospitals first.

**Chosen criterion:** severity (access below 30%, then infant mortality), not the number of people. **Alternative set aside:** Nigeria, with 89.6 million people without electricity and infant mortality of 75.7 per 1,000, but 55.4% access.

**Why act:** from 2000 to 2019 access went from 6.0% to 14.3% in the Central African Republic and from 3.2% to 8.4% in Chad. At the same linear pace it would take about 196 and 333 years to reach 100% (an order of magnitude, not a forecast). *Query 8*

Correlation is not causation: income, water, hygiene and healthcare can affect both.

## Repository contents

| File | Description |
|---|---|
| `progetto_sviluppo_sostenibile_v2.sql` | Full SQL script; comments are in Italian |
| `Too little power, too many infant deaths.pdf` | 12-slide report |

## Data

- [Global Country Information Dataset 2023](https://www.kaggle.com/datasets/nelgiriyewithana/countries-of-the-world-2023)
- [Global Data on Sustainable Energy](https://www.kaggle.com/datasets/anshtanwar/global-data-on-sustainable-energy)

The original files are not included in the repository: download them from the links above.

## How to reproduce the analysis

1. Create a PostgreSQL database.
2. Import the two CSV files into the tables `staging_countries_2023` and `staging_sustainable_energy`, with text columns and the names used in the script.
3. Run `progetto_sviluppo_sostenibile_v2.sql`.

## Method

1. **Inspection** of the raw tables.
2. **Cleaning** of numeric fields and fix of one unreadable country name.
3. **JOIN** on country name, with a mapping table for different spellings: 170 of 195 countries matched.
4. **Analysis:** rankings, 2000-2020 time series, correlations.

SQL techniques: CTEs, `JOIN`, window functions (`RANK`, `LAG`), `CORR`, `REGEXP_REPLACE`, views.

## Limitations

- The energy data used in the cross-country comparison are from 2019. For 2020, the renewable share is available for one country only.
- The dataset is labelled 2023, but some indicators may refer to earlier years.
- 25 countries are not matched, including Russia, Tanzania and Vietnam.
- Cross-country averages are simple, not weighted by population.
- The renewable share includes traditional biomass.
