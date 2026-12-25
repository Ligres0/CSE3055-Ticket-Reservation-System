# Concert & Theater Ticket Reservation System - PS4

ASP.NET Core (Razor Pages, .NET 10) application on the Step #3 database.

## Requirements

- .NET SDK 10
- SQL Server with the database `CSE3055_150123003`, built with `PS3/sql/00_run_all.sql`

## Run

From the `src` folder:

```
dotnet run
```

Then open http://localhost:5080. The demo accounts are listed in `manifest_PS4.yaml`.

## Connection settings

The application connects with your Windows account, so there is no database password.
The default server is `localhost\SQLEXPRESS`. If yours has another name, create
`appsettings.Local.json` in the `src` folder:

```json
{
  "ConnectionStrings": {
    "Default": "Server=localhost;Database=CSE3055_150123003;Integrated Security=true;TrustServerCertificate=true"
  }
}
```

## Ticket package and registration

An organizer can create a package from at least two non-overlapping sessions
currently on sale. Copy the booking link after creation and open it as a
customer, or enter the real package and session IDs on Book package. Choose one
seat per session; the existing reservation and payment procedures apply the
discount and validate membership, availability and sales periods. PS3 exposes
no package catalogue view, so this screen does not list saved packages.

New customers can create an account on the login page. Registration uses the
PS3 registration procedure and the same password hashing format as login.
