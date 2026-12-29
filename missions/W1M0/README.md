# W1M0 — SQLite 기본 SQL 실습

실습 노트북: [practice1-1.ipynb](practice1-1.ipynb). 노트북의 `northwind.db`는 같은 폴더에 있다.

## 미션 개요

- 2인 팀으로 로컬 PC에서 SQLite를 사용해 기본 SQL을 복습하는 튜토리얼이었다.
- Jupyter Notebook에서 pandas와 SQL을 활용해 쿼리를 실행하고, 실습 내용을 노트북으로 작성해 제출하는 과제였다.

## 시도한 방법

- Python의 `sqlite3`로 로컬 SQLite 데이터베이스에 연결했다. (Mac은 이미 기본적으로 설치된 것을 확인)
- pandas로 고객과 주문 데이터를 만들고, SQLite 테이블에 저장했다.
- `pd.read_sql_query()`로 고객 조회, 조건 검색과 정렬, `NULL` 검색, 고객별 주문 집계, 주문 횟수에 따른 `HAVING` 조건을 실습했다.

## 문제 및 해결 과정

- 지급받은 맥북에 실습에 필요한 기본 도구가 설치되어 있지 않아 환경 설정에 예상보다 오래 걸렸다.
- Python을 설치하고 가상환경을 만든 뒤, 해당 환경에 Jupyter Notebook과 실습에 필요한 패키지를 설치했다.
- 옆자리 팀원과 설치 및 설정 과정을 의논하며 환경을 구성했고, 이후 노트북에서 SQLite 쿼리를 실행할 수 있었다.

## 배운 점
- pandas에서 read_sql_query()로 SQLite 데이터를 조회하거나 to_sql()로 저장할 때는 데이터베이스 연결 객체가 필요하다는 것을 알게 됐다.
- 기초적인 SQL 문법을 다시 재활하는 시간이 되었다.
  - `WHERE`와 `ORDER BY`로 조회 결과를 조건에 맞게 검색하고 정렬하는 방법을 복습했다.
  - 값이 없는 데이터를 찾을 때는 `= NULL` 대신 `IS NULL`을 사용한다. (NULL 비교 주의점 중 하나)
  - `JOIN`과 `GROUP BY`로 고객별 주문 횟수와 총액을 집계하고, `HAVING`으로 집계 결과에 조건을 적용하는 방법을 복습했다.
