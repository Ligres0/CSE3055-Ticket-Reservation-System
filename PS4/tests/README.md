# Stage 6 database integration tests

These files are separate from the application and PS3 submission scripts.
They use disposable fixtures, not the normal project database. All mutation
scripts require the database name `Stage6_150123003`. Never run them against
your normal project database or a database containing important data.

1. In a **temporary copy** of `PS3/sql/00_run_all.sql`, set DbName to
   `Stage6_150123003` and SqlDir to the absolute path to the PS3 sql folder.
   Run this copy with SSMS SQLCMD mode or sqlcmd. It drops and recreates
   only the named test database and runs the existing PS3 tests.
2. Generate the read-contract checks (Python 3) and run them. From the repo root,
   using Windows integrated authentication and your SQL Server instance:

   ```powershell
   python PS4/tests/check_contracts.py contracts.sql
   sqlcmd -S ".\SQLEXPRESS" -E -C -b -d Stage6_150123003 -i contracts.sql
   sqlcmd -S ".\SQLEXPRESS" -E -C -b -d Stage6_150123003 -i PS4/tests/integration.sql
   sqlcmd -S ".\SQLEXPRESS" -E -C -b -d Stage6_150123003 -i PS4/tests/package_registration.sql
   ```

3. Run the two concurrency workers in two terminals less than four seconds apart:

   ```powershell
   sqlcmd -S ".\SQLEXPRESS" -E -C -b -d Stage6_150123003 -v Customer=151 -i PS4/tests/concurrent_reserve.sql
   ```

   ```powershell
   sqlcmd -S ".\SQLEXPRESS" -E -C -b -d Stage6_150123003 -v Customer=152 -i PS4/tests/concurrent_reserve.sql
   ```

   After both finish, verify the result:

   ```powershell
   sqlcmd -S ".\SQLEXPRESS" -E -C -b -d Stage6_150123003 -i PS4/tests/concurrent_verify.sql
   ```

   Expect one WIN and one REJECT (50043), with one active ticket and one
   pending reservation at the end. Rebuild the test DB before repeating the suite.

The SQL tests assert persistent state after accepted and rejected workflows.
A SQL pass does not replace `dotnet build` or browser tests. See
`results.txt` for the recorded run and `manual-checklist.md` for remaining tests.
