# Assets Sync
- Test implementation in "Automation - Trigger Assets Sync.json".
- Jira provides a REST API to trigger Assets sync. 
- You must manually create a sync from Assets settings once, point it to a CSV file via a public URL.
- Then you can retrieve the sync's id and trigger it via REST API.
- Asset object must map Azure's id to a property with different name - because that will clash with Asset object's id and become inaccessible.
## Cons
- The CSV file must be publicly accessible, so no private data can be inside.

# Add Azure Group to User
- Test implementation in "Automation - Add Azure Group to User.json".
- Issue needs a field to store a single Assets group object.
- Issue needs a field to store multiple Assets user objects. 
## Cons
- Automation limitation - no real for-each loop, only branches. Branches and synchronous with main automation, and cannot return values.  
- Automation limitation - cannot nest branches.
- Automation limitation - No if-then-else if branch is used. 
- Due to the above limitations, cannot work with multiple groups + multiple users. Only single group with multiple users.
- Due to the above limitations, cannot provide logging for all possible results. 

# Azure Export
- Powershell script "AzureADToCSV.ps1" implemented.
- Can be used to export Azure users/groups to CSV files.