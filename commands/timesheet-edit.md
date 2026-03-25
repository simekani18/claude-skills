# Timesheet Editor

Add, delete, or modify individual timesheet entries on https://employee.entelect.co.za/Timesheet using browser automation.

## Setup

Use `mcp__claude-in-chrome__tabs_context_mcp` to get browser context. Navigate to https://employee.entelect.co.za/Timesheet if not already there.

## Read Current Entries

First, read the current state:
```javascript
const vm = ko.dataFor(document.body);
const days = vm.timesheetDays();
const all = days.map(d => ({
  date: d.Date.split('T')[0],
  entries: (d.TimesheetEntries || []).map(e => ({
    EntryId: e.EntryId,
    ProjectName: e.ProjectName,
    CategoryName: e.CategoryName,
    Description: e.Description,
    DurationInHours: e.DurationInHours,
    Billable: e.Billable,
    WorkedFromLocationId: e.WorkedFromLocationId
  })),
  totalHours: (d.TimesheetEntries || []).reduce((sum, e) => sum + e.DurationInHours, 0)
}));
JSON.stringify(all.filter(d => d.entries.length > 0), null, 2)
```

Show the user their entries in a readable table format.

## Project & Category Quick Reference

**R - FNB - Backbase (2006)**: Development (6031), Planning (6032), Analysis and Design (6030), Support (6033), Quality Assurance (6034), UX Design (6035), DTO (7826)
**Meetings and Reviews (1105)**: Review Attendance (3636), Review Facilitation (3637), Online Review Capture (3638), One On One Attendance (3639), One On One Facilitation (3640), Other (3641)
**Social Events (1106)**: Team Lunch Attendance (3644), Team Building Attendance (3645), Social Club Attendance (3646)
**Training (1104)**: DOJO Attendance (3634), Internal Training Preparation (3635), External Training Attendance (3633)
**Remote Culture (1976)**: Other (5927)

## User Preferences
- Meetings/reviews go under R - FNB - Backbase > Planning (6032), never under Meetings and Reviews project
- Celebration Friday goes under R - FNB - Backbase > Planning (6032)
- Entelect internal events (Engage, Levelling) go under Meetings and Reviews > Other (3641)
- Roll Call prep goes under Remote Culture > Other (5927), non-billable
- Descriptions should be informal, no PR numbers, no git jargon like "merge release"
- Default location: Entelect (3)

## Actions

Parse the user's request to determine the action:

### Add Entry
```javascript
new Promise((resolve, reject) => {
  $.post('/Timesheet/AddTimesheetEntry', {
    TimesheetEntryId: 0,
    EmployeeId: 3739,
    Date: '<YYYY-MM-DD>',
    CategoryId: <CATEGORY_ID>,
    Hours: <HOURS>,
    Minutes: <MINUTES>,
    TicketNumber: '',
    Description: '<DESCRIPTION>',
    SentimentId: 1,
    Billable: <true|false>,
    WorkedFromHome: false,
    WorkedFromLocationDefault: 3,
    WorkedFromLocationId: 3,
    'Locations[0][name]': 'Home',
    'Locations[0][value]': 2,
    'Locations[1][name]': 'Entelect',
    'Locations[1][value]': 3,
    'Locations[2][name]': 'Client',
    'Locations[2][value]': 4,
    'Locations[3][name]': 'Other',
    'Locations[3][value]': 5
  }).done(data => resolve(JSON.stringify(data))).fail((j, t, e) => reject(e));
})
```

### Delete Entry
```javascript
new Promise((resolve, reject) => {
  $.post('/Timesheet/DeleteTimesheetEntry', { TimesheetEntryId: <ENTRY_ID> })
    .done(data => resolve(JSON.stringify(data))).fail((j, t, e) => reject(e));
})
```

### Update Entry (delete + re-add)
To update an entry, delete the old one and add a new one with the updated values.

## Workflow

1. Read current entries and show them to the user
2. Parse the user's request (add/delete/modify)
3. Show what will change and ask for confirmation
4. Execute the change via the API
5. Reload and verify

## User Arguments

$ARGUMENTS
