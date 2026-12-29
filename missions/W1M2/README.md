# W1M2 — Ubuntu VM의 MySQL에 접속해 CRUD 실습

Mac 안에 Ubuntu Server VM을 만들고, VM에서 실행 중인 MySQL에 Mac의 Jupyter Notebook으로 접속했다. `W1M2.ipynb`에서 테이블 생성, CRUD, 트랜잭션, 파라미터 바인딩을 실습했다.

## 환경과 네트워크

| 항목 | 확인한 값 |
| --- | --- |
| 호스트 | macOS, Apple Silicon (`arm64`) |
| 가상화 도구 | UTM |
| 게스트 OS | Ubuntu Server 26.04.1 LTS (`aarch64`), GUI 없음 |
| CPU | 2 vCPU (`nproc`) |
| 메모리 | 3.3 GiB (`free -h`) |
| 가상 디스크 | 20 GB. LVM 기본 구성으로 `/`에 약 10 GB 할당 |
| VM 네트워크 인터페이스 | `enp0s1` |
| 실습 중 확인한 VM IPv4 | `192.168.64.2/24` (DHCP 주소이므로 달라질 수 있음) |
| MySQL | 8.4.13 (`mysql --version`) |

UTM의 **macOS Shared Network**를 선택했다. VM이 Ubuntu 패키지를 내려받을 수 있고, Mac에서 VM으로 SSH와 MySQL 접속을 하기에도 간단했기 때문이다. 브리지 모드처럼 VM을 집 네트워크의 별도 기기로 둘 필요가 없었고, 별도 포트포워딩도 설정하지 않았다. VM은 `192.168.64.2`를 받았고, Mac에서 SSH(22번)와 MySQL(3306번)로 접속했다. `127.0.0.1`은 각 컴퓨터의 자기 자신을 뜻하므로 Mac에서 VM의 MySQL에 접속할 때는 VM IP를 사용한다.

```text
Mac 터미널 ── SSH:22 ──────────> Ubuntu VM 관리
Mac Jupyter ── PyMySQL/TCP:3306 ──> VM의 MySQL → softeer DB
```

VM 정보는 `cat /etc/os-release`, `nproc`, `free -h`, `df -h`, `ip addr`로 확인했다. 설치 직후 `df -h`에서 `/`는 9.8 GB 중 3.8 GB 사용, 5.6 GB 여유였다. LVM 볼륨 그룹에는 약 7.3 GB의 미할당 공간이 남아 있어 필요하면 나중에 `/`를 확장할 수 있다.

## 설치와 설정

Ubuntu Server ARM64 ISO로 VM을 만들었다. 설치 중 OpenSSH server를 선택했고, Ubuntu 설치 후 ISO를 가상 드라이브에서 꺼내 가상 디스크로 재부팅했다. Ubuntu 계정은 `softeer_dh`, VM 이름은 `softeer-vm`으로 정했다.

VM에서 확인·설치한 주요 명령:

```bash
ip -4 addr
systemctl status ssh --no-pager
sudo apt update
apt-cache policy mysql-server
sudo apt install mysql-server
mysql --version
systemctl status mysql --no-pager
sudo mysql_secure_installation
sudo ss -tlnp | grep 3306
```

`apt-cache policy mysql-server`의 설치 후보는 8.4.13이었다. `mysql_secure_installation`에서는 익명 사용자와 기본 `test` DB를 제거하고, 원격 root 로그인을 차단한 뒤 권한 변경을 반영했다. root는 VM 내부의 `auth_socket` 방식으로 관리하며 Mac에서 root로 접속하지 않는다.

처음에는 MySQL이 `127.0.0.1:3306`에서만 대기했다. `/etc/mysql/mysql.conf.d/mysqld.cnf`의 설정을 아래처럼 바꿔 VM 내부와 Mac에서의 접속을 모두 받게 했다. `mysqlx-bind-address`는 변경하지 않았다.

```ini
bind-address = 127.0.0.1,192.168.64.2
```

```bash
sudo systemctl restart mysql
sudo ss -tlnp | grep 3306
```

재시작 뒤 `127.0.0.1:3306`과 `192.168.64.2:3306`에서 대기하는 것을 확인했다. VM IP가 바뀌면 `bind-address`와 Mac의 `.env`에 적은 `DB_HOST`도 새 IP에 맞춰 변경해야 한다.

VM 내부에서 `softeer` DB와 `softeer_dh` MySQL 계정을 만들었다. 비밀번호는 SQL 예시에 기록하지 않는다. `SHOW GRANTS`로 이 계정의 작업 권한이 `softeer.*`에만 부여된 것을 확인했다. `USAGE ON *.*`는 전역 DB 작업 권한이 아니다.

```sql
CREATE DATABASE softeer CHARACTER SET utf8mb4;
CREATE USER 'softeer_dh'@'192.168.64.%' IDENTIFIED BY '<비밀번호>';
GRANT ALL PRIVILEGES ON softeer.* TO 'softeer_dh'@'192.168.64.%';
SHOW GRANTS FOR 'softeer_dh'@'192.168.64.%';
```

Mac에서 `ssh softeer_dh@192.168.64.2`로 VM에 접속했다. `nc -vz 192.168.64.2 3306`으로 포트 연결을 확인하고, 이후 PyMySQL로 실제 `softeer` DB 로그인과 MySQL 버전 조회까지 확인했다.

## Python 환경과 실행

실습 당시 Mac에서 프로젝트 전용 `.venv`를 만들고 `PyMySQL`, `python-dotenv`, Jupyter, `ipykernel`을 설치했다. 노트북은 당시 실행 결과를 보존한 채 이 폴더로 옮겼다. 설치된 의존성은 `requirements.txt`에 기록했다.

```bash
python3 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
jupyter notebook
```

노트북의 접속 정보는 `.env`에서 읽는다. 실제 `.env`와 `.venv/`는 저장소 루트의 `.gitignore`에서 제외했고, `.env.example`에는 비밀번호와 실제 VM IP를 적지 않았다. 새 환경에서 실행할 때는 이 폴더에서 가상환경을 만들고 `.env.example`을 복사한 뒤 자신의 VM IP와 비밀번호를 채운다.

```bash
cp .env.example .env
```

이후 `.env`의 `DB_HOST`를 자신의 VM IP로, `DB_PASSWORD`를 실제 비밀번호로 바꾼다. 접속 계정과 DB 이름도 환경이 다르면 맞춰 바꾼다.

## 노트북에서 확인한 결과

- `member`, `orders` 테이블을 만들고 회원 6명, 주문 10건을 입력했다. 단건 `execute`와 여러 건의 `executemany`를 모두 사용했다.
- 전체 회원, 특정 이메일의 회원, 회원별 주문 건수·총금액을 조회했다. `LEFT JOIN`으로 주문 없는 회원도 표시하고, `COALESCE`로 합계의 `NULL`을 0으로 바꿨다.
- 이메일 변경 후 다시 조회했다. 이미 있는 이메일로 변경할 때는 `UNIQUE` 오류가 발생했고 변경 전 값이 유지됐다.
- 주문이 있는 회원의 삭제는 `ON DELETE RESTRICT`로 거부됐다. 실습에서는 해당 주문을 먼저 삭제하고 회원을 삭제하는 두 작업을 한 트랜잭션으로 묶었다. 업무에서 주문 이력을 보존해야 한다면 탈퇴 상태를 기록하는 논리 삭제가 더 적절할 수 있다.
- 두 번째 주문에서 수량 제약 오류를 일으켰다. `autocommit=False`에서 `rollback()` 후 첫 주문은 0건, `autocommit=True`에서는 먼저 성공한 주문이 1건 남았다.
- SQL Injection 보너스에서는 문자열 조립으로 이메일 검색 조건을 우회해 5명이 조회됐고, 같은 입력을 `%s`로 바인딩했을 때는 0명이 조회됐다. 문자열 조립은 취약점 재현용 조회에만 사용했다.

## 보너스 확인

VM을 재부팅하고 다시 SSH로 접속한 뒤 `systemctl is-enabled mysql`은 `enabled`, `systemctl is-active mysql`은 `active`로 확인했다. MySQL이 재부팅 후 자동으로 시작됐다.

VM 내부에서 다음 명령으로 DB를 백업하고 새 DB에 복원했다. 원본과 복원본의 `member`, `orders` 행 수가 각각 같음을 확인했다.

```bash
sudo mysqldump --single-transaction softeer > softeer_backup.sql
sudo mysql -e "CREATE DATABASE softeer_restore CHARACTER SET utf8mb4"
sudo mysql softeer_restore < softeer_backup.sql
```

복원 확인용 `softeer_restore`는 관리자 계정으로 만들었다. 실습용 `softeer_dh` MySQL 계정에는 원래 DB인 `softeer`에 대한 권한만 부여했다.

## 겪은 문제

- **Mac에서 PyMySQL 접속 시 `No route to host`:** 앞서 `nc`로는 3306 포트 연결이 성공했지만 Python 접속은 실패했다. macOS의 네트워크 접근 권한 팝업을 허용한 뒤 같은 코드로 접속이 성공했다.
- **MySQL이 VM 내부 주소에서만 대기:** 처음 `ss -tlnp` 결과가 `127.0.0.1:3306`이었다. `bind-address`에 VM 네트워크 주소를 추가하고 MySQL을 재시작해 Mac에서 접속할 수 있게 했다.

## 팀 토의 메모

### 가상화 도구와 네트워크 모드

이번에는 UTM으로 Ubuntu Server VM을 만들었고, 팀원들은 모두 공유 네트워크 모드를 사용했다. 공유 네트워크에서는 VM이 인터넷에 접속해 패키지를 설치할 수 있고, 호스트 PC에서도 VM의 SSH와 MySQL에 접속하기 쉬웠다. 별도 포트포워딩을 설정하지 않아도 된 점이 편했다. 반면 VM이 집이나 회사 네트워크의 독립된 기기처럼 직접 보이는 구성은 아니어서, 다른 PC에서도 접속해야 한다면 네트워크 설정을 추가로 검토해야 한다. VM IP는 DHCP로 바뀔 수 있으므로 접속 주소와 MySQL의 `bind-address`를 다시 확인해야 할 수도 있다.

### 삭제 방식

노트북에서는 외래키 동작을 확인하려고 주문을 먼저 지우고 회원을 물리 삭제했다. 실제 데이터 파이프라인을 운영한다면 회원은 **논리 삭제**하는 편이 더 적절하다고 생각한다. 회원 행에 탈퇴 상태나 탈퇴 일시를 남기면 주문 이력과 회원의 연결을 유지할 수 있고, 나중에 집계 결과를 검증하거나 삭제 전후의 변화를 추적하기도 쉽다. 대신 일반 조회와 분석에서는 탈퇴 회원을 포함할지 명확히 정하고, 필요한 곳에 상태 조건을 적용해야 한다.
