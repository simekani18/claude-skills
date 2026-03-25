# Timesheet Generator

Generate a weekly timesheet based on git commits, GitHub PRs, and calendar meetings, then fill it in on https://employee.entelect.co.za/Timesheet using browser automation.

## Step 1: Determine Date Range

If the user provides dates, use those. Otherwise, use the current week (Monday to Friday).

## Step 2: Gather Data

Run these commands in parallel:

```bash
# Get git commits
git log --all --author="simekani" --since="<start_date>" --until="<end_date + 1 day>" --pretty=format:"%h %ad %s" --date=short

# Get GitHub PRs
gh pr list --author="@me" --state=all --limit=30

# Get PRs reviewed
gh pr list --state=all --search="reviewed-by:@me" --limit=20
```

## Step 3: Request Calendar

Ask the user: "Please share a screenshot of your calendar for the week so I can include your meetings."

## Step 4: Check Existing Timesheet Entries

Before generating new entries, check what's already on the timesheet page. Use `mcp__claude-in-chrome__tabs_context_mcp` to get the browser context, then navigate to https://employee.entelect.co.za/Timesheet if not already there.

Run this JavaScript via `mcp__claude-in-chrome__javascript_tool` to read existing entries:

```javascript
const vm = ko.dataFor(document.body);
const days = vm.timesheetDays();
const existing = days.map(d => ({
  date: d.Date,
  isHoliday: d.IsHoliday,
  entries: (d.TimesheetEntries || []).map(e => ({
    ProjectName: e.ProjectName,
    CategoryName: e.CategoryName,
    Description: e.Description,
    DurationInHours: e.DurationInHours,
    EntryId: e.EntryId
  })),
  totalHours: (d.TimesheetEntries || []).reduce((sum, e) => sum + e.DurationInHours, 0)
}));
JSON.stringify(existing, null, 2)
```

Only generate entries for days that need more hours (total < 8h). Skip weekends unless the user asks.

## Step 5: Analyze and Categorize

Map commits and PRs to these project/category combos:

### Project & Category ID Reference

**R - FNB - Backbase (ProjectId: 2006)** - Billable
| CategoryId | Name | Use For |
|-----------|------|---------|
| 6031 | Development | Coding, bug fixes, features, refactoring, merge conflicts, PR work |
| 6032 | Planning | Standups, catch ups, sprint planning, retro, pre-planning |
| 6030 | Analysis and Design | Design discussions, architecture, analysis |
| 6033 | Support | Support tasks, incident response |
| 6034 | Quality Assurance | Testing, QA, test writing |
| 6035 | UX Design | UX work |
| 7826 | DTO | DTO (non-billable) |

**Meetings and Reviews (ProjectId: 1105)** - Non-billable
| CategoryId | Name | Use For |
|-----------|------|---------|
| 3636 | Review Attendance | Attending code reviews, PR reviews, tech reviews |
| 3637 | Review Facilitation | Facilitating reviews |
| 3638 | Online Review Capture | Online review capture |
| 3639 | One On One Attendance | 1:1 meetings (attending) |
| 3640 | One On One Facilitation | 1:1 meetings (facilitating) |
| 3641 | Other | Other meetings not fitting above |

**Social Events (ProjectId: 1106)** - Non-billable
| CategoryId | Name | Use For |
|-----------|------|---------|
| 3642 | Ohana | Team events, Celebration Friday, team lunch |

**Training (ProjectId: 1103)** - Non-billable
| CategoryId | Name | Use For |
|-----------|------|---------|
| Check categories | Training | Compliance training, learning, courses |

**Other (ProjectId: varies)** - check dropdown for admin tasks

### Activity Mapping Rules

| Activity | ProjectId | CategoryId | Billable |
|----------|-----------|-----------|----------|
| Coding / Bug fixes / Features / Refactoring | 2006 | 6031 (Development) | true |
| Standups / Planning / Catch ups / Retro | 2006 | 6032 (Planning) | true |
| Dev Testing / QA | 2006 | 6034 (Quality Assurance) | true |
| Code Reviews (PRs reviewed) | 1105 | 3636 (Review Attendance) | false |
| 1:1 Meetings | 1105 | 3639 (One On One Attendance) | false |
| Team Events / Celebrations | 1106 | 3642 (Ohana) | false |
| Compliance Training | Training project | Training category | false |
| Admin / Email / Slack | 2006 | 6033 (Support) | true |

## Step 6: Generate Timesheet Entries

For each day that needs entries (where existing hours < 8), create entries that:
- Fill up to exactly **8 hours** total (including any existing entries)
- Use minimum **30 min** blocks (0.5h)
- Group related work into logical entries (don't create too many small entries, aim for 2-4 per day)
- Default location: **Entelect** (WorkedFromLocationId: 3)
- Default sentiment: **1** (happy)

### Time Allocation Guidelines

**Days with many commits/PRs:**
- 4-5h Development (6031)
- 1-2h Quality Assurance (6034)
- 0.5-1h Review Attendance (3636) for code reviews
- Rest: Planning (6032) for meetings

**Days with few/no commits:**
- Likely meeting-heavy or planning day
- Fill with: Planning, Review Attendance, Support
- Check calendar for clues

**Fridays:**
- Often have team events (Celebration Friday)
- May have 1:1 meetings
- Include sprint wrap-up / testing

## Step 7: Present Entries for Approval

Show the user a table of ALL entries to be added:

```
## Proposed Timesheet Entries

### <Day>, <Date> (existing: Xh, adding: Yh)
| Project | Category | Hours | Description | Location |
|---------|----------|-------|-------------|----------|
| R - FNB - Backbase | Development | 5h | ACT rules implementation, ... | Entelect |
| R - FNB - Backbase | Planning | 1.5h | Standup, Mobile Catch Up | Entelect |
| ... | ... | ... | ... | ... |

(Repeat for each day needing entries)
```

**Ask the user to confirm before submitting.** Wait for explicit approval.

## Step 8: Submit Entries via Browser

After user approval, use `mcp__claude-in-chrome__javascript_tool` to submit each entry via the API.

First, get the EmployeeId:
```javascript
const vm = ko.dataFor(document.body);
const days = vm.timesheetDays();
const existingEntry = days.flatMap(d => d.TimesheetEntries || []).find(e => e.EntryId);
existingEntry ? existingEntry.EntryId : null;
// If no existing entries, we need the employeeId from the page
```

For each entry, submit via jQuery `$.post` (IMPORTANT: use `$.post` not `fetch` to ensure cookies are sent):
```javascript
(async () => {
  function addEntry(date, categoryId, hours, minutes, description, billable) {
    return new Promise((resolve, reject) => {
      $.post('/Timesheet/AddTimesheetEntry', {
        TimesheetEntryId: 0,
        EmployeeId: 3739,
        Date: date,
        CategoryId: categoryId,
        Hours: hours,
        Minutes: minutes,
        TicketNumber: '',
        Description: description,
        SentimentId: 1,
        Billable: billable,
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
      }).done(data => resolve(data)).fail((j, t, e) => reject(e));
    });
  }

  const entries = [
    // { date: 'YYYY-MM-DD', catId: XXXX, h: X, m: X, desc: '...', bill: true/false },
  ];

  const results = [];
  for (const e of entries) {
    try {
      const r = await addEntry(e.date, e.catId, e.h, e.m, e.desc, e.bill);
      results.push({ date: e.date, desc: e.desc.substring(0, 35), success: r.success, entryId: r.entryId });
    } catch (err) {
      results.push({ date: e.date, desc: e.desc.substring(0, 35), success: false, error: String(err) });
    }
  }
  return JSON.stringify(results, null, 2);
})()
```

**IMPORTANT:** Must use `$.post` (jQuery) not `fetch` - fetch doesn't include auth cookies properly.
**IMPORTANT:** Must include `WorkedFromLocationId: 3` (Entelect) - without this the API returns "Please select a worked from option."

**EmployeeId is 3739.**

After submitting all entries, reload the timesheet page to verify:
```javascript
window.location.reload();
```

Then take a screenshot to show the user the filled-in timesheet.

## Step 9: Report Results

After submission, report:
- How many entries were added
- Which days were filled
- Total hours for the week
- Any errors encountered

## Common Meetings to Include

- Stand up: FNB Backbase (daily, 30 min)
- Mobile Catch Up (weekly, ~1h)
- Mobile Pre-planning (weekly, ~1.5h)
- Team Ohana events (Celebration Friday, Team Lunch)
- 1:1 Catch ups (Simekani - Megan, etc.)
- Bugs Logging / Triage meetings
- Transaction Activity meetings

## Common Admin Tasks

- Timesheet submission (30 min)
- FNB Compliance Training (1-1.5h)
- Email / Slack catch up (30 min)
- Sprint planning / retro

## User Arguments

$ARGUMENTS
