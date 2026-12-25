# Remaining PS4 browser checks

Use the updated repo, the project database, and the four demo accounts in
manifest_PS4.yaml. Test destructive/demo actions in a disposable database
if you need to preserve existing records. Do not rerun 00_run_all against
a database that contains work you want to keep.

- [ ] Build and start: dotnet build; dotnet run (PS4/src).
- [ ] Verify each role can log in and only sees its own navigation. Log out
      and open a protected URL; test a Customer against /Admin/Dashboard,
      /Organizer/Revenue and /Halls/Index. Test cross-owner edit and delete URLs.
- [ ] Four CRUD modules: create, list, edit and delete a disposable draft
      event, empty venue, empty hall and unused seat category; verify protected
      delete and invalid form rejection. Venue creation/deletion is admin-only.
- [ ] Organizer: add a session to a draft event, verify publication and seats;
      reject an overlapping session and excessive category limit. Compare
      EVENT, EVENT_SESSION, SESSION_CATEGORY and SESSION_SEAT before/after.
- [ ] Customer: search/filter/sort/paginate; reserve one seat, pay, view the
      issued ticket; retry the same seat or payment and verify no duplicate.
      Compare RESERVATION, TICKET, SESSION_SEAT, PAYMENT, COMMISSION.
- [ ] Admin: process expired holds, verify refund rejection and approval,
      organizer verification, commission settlement, dashboard and audit filters.
      Check related records before and after the decisions.
- [ ] Organizer package: create two non-overlapping sessions with sales open,
      create package, share booking link. Customer chooses one seat per session,
      verifies discount and pays. Try incorrect package ID or membership.
- [ ] Verify Organizer revenue reflects the purchase, VenueManager only sees
      own venues/halls, and new Customer can register and log in. Try duplicate
      email, mismatched password and invalid referrer.
- [ ] Capture screenshots of each required workflow success, rejection and
      unchanged/rolled-back DB state for the submission report.
