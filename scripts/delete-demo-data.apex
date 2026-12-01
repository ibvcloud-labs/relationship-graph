// Removes everything created by seed-demo-data.apex.
//
// Description is a long text area, so SOQL cannot filter on it. Narrow with a
// name filter, then confirm the marker in Apex - that way a record merely named
// 'Northwind something' by a real user is never deleted.
final String MARKER = 'RELATIONSHIP_MAP_DEMO';

List<Opportunity> opportunities = new List<Opportunity>();
for (Opportunity o : [SELECT Id, Description FROM Opportunity WHERE Account.Name LIKE 'Northwind%']) {
    if (o.Description == MARKER) opportunities.add(o);
}
if (!opportunities.isEmpty()) delete opportunities;

List<Contact> contacts = new List<Contact>();
for (Contact c : [SELECT Id, Description FROM Contact WHERE Account.Name LIKE 'Northwind%']) {
    if (c.Description == MARKER) contacts.add(c);
}
if (!contacts.isEmpty()) delete contacts;

List<Account> accounts = new List<Account>();
for (Account a : [SELECT Id, Description, Jigsaw FROM Account WHERE Name LIKE 'Northwind%']) {
    // the enriched account carries the short marker in Jigsaw; the rest use Description
    if (a.Description == MARKER || a.Jigsaw == 'RG_DEMO') accounts.add(a);
}
if (!accounts.isEmpty()) delete accounts;

System.debug(LoggingLevel.ERROR,
    'REMOVED=' + opportunities.size() + ' opportunities, ' + contacts.size() + ' contacts, ' + accounts.size() + ' accounts');
