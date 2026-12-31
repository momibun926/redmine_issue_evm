# Pages and navigation

The list of the plugin's pages and how they link to each other (a site map and a navigation
diagram), so that users and developers can see at a glance where each page leads. For what each page
shows, see the [Feature reference](features.md).

[Back to contents](index.md)

## 1. Site map

```
The "EVM" tab of the project menu
└─ Main page (without a common setting yet, you go to New common setting)
   ├─ Top right
   │  ├─ Explanation (dialog)
   │  ├─ Project report ─────────────── New report
   │  ├─ Report list ───────────────── Show / edit / delete a report
   │  └─ Common setting ────────────── Edit the common setting
   ├─ Plan overview
   │  ├─ Parent issues hold estimated time (band) ─ Parent issues with estimated time
   │  ├─ Baseline variance (inside the card)
   │  │  ├─ An item marked "Changed" ───────────── Baseline variance details
   │  │  └─ New baseline
   │  └─ Review the plan
   │     ├─ Excluded issues
   │     └─ Baseline history ─────────── Show / edit / delete a baseline
   └─ Status against the plan
      ├─ Issues not started or not finished (the rows of the SV card)
      ├─ Issues over estimate (the rows of the CV card)
      └─ Find the causes of delays (with the two above, six pages that switch between each other at the top right)
         ├─ Versions
         ├─ Assignees
         ├─ Parent issues
         └─ Trackers

Other ways in
├─ The "EVM" box of the project overview page ─ Main page
└─ Activity and search ─ Baseline detail, Show report
```

## 2. Navigation diagram

An arrow is a move by a link or a button on the page. An arrow to a box means that every page in
the box can be opened. A dotted arrow is where you go after saving. Each link is shown only when you
have its permission.

```mermaid
flowchart TD
  TAB["EVM tab"] --> MAIN
  OVW["Project overview<br/>EVM box"] --> MAIN
  TAB -. "no common setting" .-> setting_new["New common setting"]
  setting_new -. "save" .-> MAIN

  MAIN["Main page"]

  MAIN --> PLAN
  MAIN --> CAUSE
  MAIN --> REPORT
  MAIN --> SET["Edit the common setting"]

  subgraph PLAN["Review the plan"]
    direction TB
    PH["Parent issues with estimated time"]
    EXC["Excluded issues"]
    DIFF["Baseline variance details"]
    baseline_new["New baseline"]
    baseline_list["Baseline history"]
    DIFF --> baseline_new
    DIFF --> baseline_list
    baseline_list --> baseline_new
    baseline_new -. "save" .-> baseline_list
  end
  baseline_list --> baseline_show["Baseline detail / Edit baseline"]
  baseline_show -. "save" .-> baseline_list

  subgraph CAUSE["Find the causes of delays (switch at the top right)"]
    direction TB
    INC["Issues not started or not finished"]
    OVR["Issues over estimate"]
    VER["Versions"]
    ASG["Assignees"]
    PAR["Parent issues"]
    TRK["Trackers"]
  end

  subgraph REPORT["Project report"]
    direction TB
    report_new["New report"]
    report_list["Report list"]
    report_new -. "save" .-> report_list
  end
  report_list --> report_show["Show report / Edit report"]
  report_show -. "save" .-> report_list
```

Every page also has **Back** to the page it was opened from, and the name of a baseline in Baseline
history opens the main page calculated with that baseline (both left out of the diagram).

## 3. The pages

In the URLs, `/projects/:id` is the identifier of the project.

| Page | URL | Permission | Opened from |
| --- | --- | --- | --- |
| Main page | `/projects/:id/evms` | View EVM (members only) | The EVM tab, the EVM box of the overview page, the name of a baseline in Baseline history (calculated with that baseline) |
| Versions | `/projects/:id/evmversions` | View EVM | Find the causes of delays |
| Assignees | `/projects/:id/evmassignees` | View EVM | Find the causes of delays |
| Parent issues | `/projects/:id/evmparentissues` | View EVM | Find the causes of delays |
| Trackers | `/projects/:id/evmtrackers` | View EVM | Find the causes of delays |
| Issues not started or not finished | `/projects/:id/evmincompletes` | View EVM | The rows of the SV card |
| Issues over estimate | `/projects/:id/evmoverruns` | View EVM | The rows of the CV card |
| Excluded issues | `/projects/:id/evmexcludes` | View EVM | Review the plan |
| Parent issues with estimated time | `/projects/:id/evmparenthours` | View EVM | The warning band of the plan overview (only when there are such issues) |
| Baseline variance details | `/projects/:id/evmbaselinediffdetails` | View EVM | The card Baseline variance (only with a baseline) |
| Baseline history | `/projects/:id/evmbaselines` | View Baseline | Review the plan, Baseline variance details |
| New baseline | `/projects/:id/evmbaselines/new` | Edit Baseline | The card Baseline variance, Baseline variance details, Baseline history |
| Baseline detail / Edit baseline | `/projects/:id/evmbaselines/:id`, `.../:id/edit` | View Baseline (editing: Edit Baseline) | Baseline history, activity, search |
| Report list | `/projects/:id/evmreports` | View Project report | Top right of the main page |
| New report | `/projects/:id/evmreports/new` | Edit Project report | **Project report** at the top right of the main page |
| Show report / Edit report | `/projects/:id/evmreports/:id`, `.../:id/edit` | View Project report / Edit Project report | Report list, activity, search |
| Common setting | `/projects/:id/evmsettings/new`, `.../:id/edit` | Edit Common Setting | Top right of the main page; from the EVM tab when there is none yet |

Baselines and reports are deleted with **Delete** on Baseline history and Report list, after a
confirmation (there is no page of its own for deleting).

## 4. What carries over between pages

* **The status date and the baseline carry over.** A page opened from the main page gets the status
  date of the main page and the baseline used in the calculation.
* **Back** returns to the page you opened the page from, and its name tells where it goes (for
  example "Back to Main"). If you change the status date on one of the pages to look into, the main
  page you return to keeps its own status date.
* **Saving goes to the list.** When you save a baseline or a report, you move to its list, with the
  saved row highlighted. **Back** on the list goes to the main page.
* The six pages to find the causes of delays switch between each other at the top right, without
  going back to the main page (the current one is in bold). **Main** at the top right always goes
  back to the main page.

## 5. Outputs that are not pages

| Output | URL | How |
| --- | --- | --- |
| CSV (PV, EV and AC of each date) | `/projects/:id/evms.csv` | **CSV** below the table of the EVM tab of the main page |
| REST API (the EVM values) | `/projects/:id/evms.json`, `.xml` | Called with an API key (see [Going further](advanced.md)) |
