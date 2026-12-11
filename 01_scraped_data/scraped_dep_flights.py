import json
from datetime import datetime, timedelta
from zoneinfo import ZoneInfo

import pandas as pd
import requests


API_URL = (
    "https://www.hongkongairport.com/"
    "flightinfo-rest/rest/flights"
)

HK_TZ = ZoneInfo("Asia/Hong_Kong")

COLUMNS = [
    "flight_date",
    "flight_no",
    "airline",
    "scheduled_time",
    "destination",
    "terminal",
    "gate",
    "aisle",
    "status",
    "codeshares",
    "observed_at",
    "raw_json",
]


def make_session():
    session = requests.Session()

    session.headers.update({
        "User-Agent": "HKIA-Departures-Research/1.0",
        "Accept": (
            "application/json, text/javascript, */*; q=0.01"
        ),
        "Referer": (
            "https://www.hongkongairport.com/"
            "en/flights/departures/passenger.page"
        ),
        "X-Requested-With": "XMLHttpRequest",
        "Cache-Control": "no-cache",
        "Pragma": "no-cache",
    })

    return session


def text(value):
    if value is None:
        return ""

    if isinstance(value, list):
        return ", ".join(text(item) for item in value)

    if isinstance(value, dict):
        return json.dumps(
            value,
            ensure_ascii=False,
            sort_keys=True,
        )

    return str(value).strip()


def fetch_departures(session, target_date):
    response = session.get(
        API_URL,
        params={
            "date": target_date.isoformat(),
            "span": 1,
            "lang": "en",
            "cargo": "false",
            "arrival": "false",
        },
        timeout=(15, 60),
    )

    response.raise_for_status()

    try:
        payload = response.json()
    except ValueError as exc:
        raise RuntimeError(
            "The endpoint did not return JSON. "
            "Check for a changed endpoint or an access restriction."
        ) from exc

    if not isinstance(payload, list):
        raise RuntimeError(
            f"Unexpected response type: {type(payload).__name__}"
        )

    matching_days = []

    for day in payload:
        if not isinstance(day, dict):
            raise RuntimeError(
                "Unexpected day-record structure."
            )

        if day.get("date") != target_date.isoformat():
            continue

        if not isinstance(day.get("list"), list):
            raise RuntimeError(
                "Expected a list of flights in the 'list' field."
            )

        matching_days.append(day)

    if not matching_days:
        raise RuntimeError(
            f"No matching date returned for {target_date}."
        )

    return matching_days


def flatten_records(days, observed_at):
    records = []

    for day in days:
        for item in day["list"]:
            if not isinstance(item, dict):
                raise RuntimeError(
                    "Unexpected flight-record structure."
                )

            flights = item.get("flight")

            if not isinstance(flights, list) or not flights:
                raise RuntimeError(
                    "Missing flight-number list; "
                    "inspect the JSON schema."
                )

            for flight in flights:
                if not isinstance(flight, dict):
                    raise RuntimeError(
                        "Unexpected flight-number structure."
                    )

                if not text(flight.get("no")):
                    raise RuntimeError(
                        "A record has no flight number."
                    )

            flight_numbers = [
                text(flight.get("no"))
                for flight in flights
            ]

            raw_json = json.dumps(
                item,
                ensure_ascii=False,
                sort_keys=True,
            )

            for flight in flights:
                flight_no = text(flight.get("no"))

                # Exclude this row's flight number.
                other_flight_numbers = [
                    number
                    for number in flight_numbers
                    if number != flight_no
                ]

                codeshares = (
                    ", ".join(other_flight_numbers)
                    if other_flight_numbers
                    else "NIL"
                )

                records.append({
                    "flight_date": day["date"],
                    "flight_no": flight_no,
                    "airline": text(flight.get("airline")),
                    "scheduled_time": text(item.get("time")),
                    "destination": text(item.get("destination")),
                    "terminal": text(item.get("terminal")),
                    "gate": text(item.get("gate")),
                    "aisle": text(item.get("aisle")),
                    "status": text(item.get("status")),
                    "codeshares": codeshares,
                    "observed_at": observed_at,
                    "raw_json": raw_json,
                })

    return records


def run_once():
    today = datetime.now(HK_TZ).date()

    # Previous 7 days counting back from today (today-7 ... today-1).
    target_dates = [
        today - timedelta(days=offset)
        for offset in range(7, 0, -1)
    ]

    days = []

    with make_session() as session:
        for target_date in target_dates:
            days.extend(fetch_departures(session, target_date))

    observed_at = datetime.now(HK_TZ).isoformat(
        timespec="seconds"
    )

    records = flatten_records(days, observed_at)

    if not records:
        raise RuntimeError(
            "Zero departure flight records returned."
        )

    df = pd.DataFrame.from_records(
        records,
        columns=COLUMNS,
    )

    # Convert each codeshare string into a list of flight numbers.
    codeshare_lists = df["codeshares"].apply(
        lambda value: [
            number.strip()
            for number in text(value).split(",")
            if number.strip()
            and number.strip().upper() != "NIL"
        ]
    )

    # Create enough columns for the largest codeshare list.
    # Keep at least one column, even if every list is empty.
    max_codeshares = max(
        1,
        max(len(numbers) for numbers in codeshare_lists),
    )

    codeshare_columns = [
        f"codeshares_{index + 1}"
        for index in range(max_codeshares)
    ]

    # Pad each list with zeros to match the number of columns.
    expanded_codeshares = pd.DataFrame(
        [
            numbers + [0] * (max_codeshares - len(numbers))
            for numbers in codeshare_lists
        ],
        columns=codeshare_columns,
        index=df.index,
    )

    # Replace the original codeshares column with the new columns.
    codeshares_position = df.columns.get_loc("codeshares")

    df = pd.concat(
        [
            df.iloc[:, :codeshares_position],
            expanded_codeshares,
            df.iloc[:, codeshares_position + 1:],
        ],
        axis=1,
    )

    # Keep all records; only sort and reset the index.
    df = (
        df.sort_values(
            by=[
                "flight_date",
                "scheduled_time",
                "flight_no",
                "airline",
            ]
        )
        .reset_index(drop=True)
    )

    print(
        f"{target_dates[0]} to {target_dates[-1]} departures: "
        f"{len(df)} records loaded into a DataFrame."
    )

    return df

def main():
    try:
        return run_once()
    except Exception as exc:
        print(f"Failed: {exc}")
        raise SystemExit(1) from exc


if __name__ == "__main__":
    df = main()

    # Format the flight date as YYYY-MM-DD.
    df["flight_date"] = pd.to_datetime(
        df["flight_date"],
        format="%Y-%m-%d",
        errors="raise",
    ).dt.strftime("%Y-%m-%d")

    # Save the original DataFrame.
    df.to_csv(
        "dept_scrape_df6.csv",
        index=False,
        encoding="utf-8-sig",
    )

    # Create a separate DataFrame, keeping all original columns.
    new_df = df.copy()

    # Define all 12 two-hour categories.
    labels = [
        f"{hour:02d}00-{hour + 1:02d}59"
        for hour in range(0, 24, 2)
    ]

    # Parse and validate scheduled times.
    scheduled_times = pd.to_datetime(
        new_df["scheduled_time"],
        format="%H:%M",
        errors="coerce",
    )

    invalid_times = scheduled_times.isna()

    if invalid_times.any():
        invalid_values = (
            new_df.loc[invalid_times, "scheduled_time"]
            .drop_duplicates()
            .tolist()
        )

        raise ValueError(
            f"Invalid scheduled_time values: {invalid_values}"
        )

    # Map hours 0–1 to category 0, 2–3 to category 1, etc.
    category_numbers = scheduled_times.dt.hour // 2

    new_df["time_category"] = pd.Categorical(
        category_numbers.map(dict(enumerate(labels))),
        categories=labels,
        ordered=True,
    )

    # Save the new DataFrame containing the time categories.
    new_df.to_csv(
        "cleaned_dept.csv",
        index=False,
        encoding="utf-8-sig",
    )

    print(
        new_df[
            ["flight_no", "scheduled_time", "time_category"]
        ].head(10)
    )

    # Optional: create a summary containing all 12 categories.
    summary_df = (
        new_df.groupby("time_category", observed=False)
        .size()
        .reset_index(name="record_count")
    )

    print(summary_df)

    summary_df.to_csv(
        "departure_time_summary.csv",
        index=False,
        encoding="utf-8-sig",
    )


from pathlib import Path

file_path = Path("cleaned_dept.csv").resolve()

print("File location:", file_path)
print("File exists:", file_path.is_file())

print(summary_df)