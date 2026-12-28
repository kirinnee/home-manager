# Weekly box report

The box is healthy. Backups ran on 5 of 7 nights.

## Status

| Part     | State | Since  |
| -------- | ----- | ------ |
| Backup   | Red   | Dec 20 |
| Obsidian | Green | Dec 1  |
| CI       | Red   | Oct 8  |

## To do

- [ ] Fix the backup lock
- [ ] Fix the Cache job
- [x] Update the flake

## Files

```filetree
home-manager/
  flake.nix
  scripts/
    backup.sh  (changed)
```

## Flow

```mermaid
flowchart TD
  A[hms] --> B[Load secrets]
  B --> C[Start backup timer]
```

## Backups per week

```fy-render
type: chart
alt: Successful nightly backups per week
---
{kind: bar, x: [Week 50, Week 51, Week 52], y: {label: Nights}, series: [{name: Backups, data: [7, 5, 6]}]}
```
