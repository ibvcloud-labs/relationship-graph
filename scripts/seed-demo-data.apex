// Demo data for screenshots and evaluation.
// Every record carries this marker so delete-demo-data.apex can remove exactly
// these and nothing else.
final String MARKER = 'RELATIONSHIP_MAP_DEMO';

Account root = new Account(Name = 'Northwind Group', Description = MARKER);
insert root;

List<Account> subs = new List<Account>{
    new Account(Name = 'Northwind UK',      ParentId = root.Id, Description = MARKER),
    new Account(Name = 'Northwind DACH',    ParentId = root.Id, Description = MARKER),
    new Account(Name = 'Northwind Nordics', ParentId = root.Id, Description = MARKER),
    new Account(Name = 'Northwind Benelux', ParentId = root.Id, Description = MARKER)
};
insert subs;

List<Account> third = new List<Account>{
    new Account(Name = 'Northwind London',     ParentId = subs[0].Id, Description = MARKER),
    new Account(Name = 'Northwind Manchester', ParentId = subs[0].Id, Description = MARKER),
    new Account(Name = 'Northwind Berlin',     ParentId = subs[1].Id, Description = MARKER),
    new Account(Name = 'Northwind Oslo',       ParentId = subs[2].Id, Description = MARKER)
};
insert third;

insert new List<Contact>{
    new Contact(FirstName = 'Dana',   LastName = 'Whitfield', AccountId = root.Id,     Description = MARKER),
    new Contact(FirstName = 'Marcus', LastName = 'Feld',      AccountId = subs[0].Id,  Description = MARKER),
    new Contact(FirstName = 'Priya',  LastName = 'Raman',     AccountId = subs[1].Id,  Description = MARKER),
    new Contact(FirstName = 'Otto',   LastName = 'Lindqvist', AccountId = subs[2].Id,  Description = MARKER),
    new Contact(FirstName = 'Sara',   LastName = 'Beaumont',  AccountId = subs[3].Id,  Description = MARKER),
    new Contact(FirstName = 'Tom',    LastName = 'Ashcroft',  AccountId = third[0].Id, Description = MARKER),
    new Contact(FirstName = 'Greta',  LastName = 'Hoffmann',  AccountId = third[2].Id, Description = MARKER)
};

// Open opportunities, so the "include open opportunities" setting has something
// to show and a third node colour appears.
Date soon = Date.today().addDays(45);
insert new List<Opportunity>{
    new Opportunity(Name = 'Platform Renewal', AccountId = subs[0].Id,  StageName = 'Negotiation/Review', CloseDate = soon, Amount = 240000, Description = MARKER),
    new Opportunity(Name = 'DACH Expansion',   AccountId = subs[1].Id,  StageName = 'Proposal/Price Quote', CloseDate = soon, Amount = 180000, Description = MARKER),
    new Opportunity(Name = 'Nordics Pilot',    AccountId = subs[2].Id,  StageName = 'Qualification', CloseDate = soon, Amount = 45000,  Description = MARKER),
    new Opportunity(Name = 'Benelux Upgrade',  AccountId = subs[3].Id,  StageName = 'Prospecting', CloseDate = soon, Amount = 60000,  Description = MARKER),
    new Opportunity(Name = 'London Refresh',   AccountId = third[0].Id, StageName = 'Value Proposition', CloseDate = soon, Amount = 95000, Description = MARKER)
};

System.debug(LoggingLevel.ERROR, 'ROOTID=' + root.Id);
