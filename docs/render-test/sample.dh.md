# Weekly box report

The box is healthy again. Backups ran on 7 of 7 nights.

## Status

| Part     | State | Since  |
| -------- | ----- | ------ |
| Backup   | Green | Dec 22 |
| Obsidian | Green | Dec 1  |
| CI       | Red   | Oct 8  |

## To do

- [x] Fix the backup lock
- [ ] Fix the Cache job
- [ ] Merge the CI fix
- [x] Update the flake

## Files

```filetree
home-manager/
  flake.nix
  scripts/
    backup.sh  (changed)
    restore.sh  (new)
```

## Flow

```mermaid
flowchart TD
  A[hms] --> B[Load secrets]
  B --> C[Start backup and Obsidian]
```

## Backups per week

```fy-render
type: chart
alt: Successful nightly backups per week
---
{kind: bar, x: [Week 50, Week 51, Week 52], y: {label: Nights}, series: [{name: Backups, data: [7, 5, 7]}]}
```
