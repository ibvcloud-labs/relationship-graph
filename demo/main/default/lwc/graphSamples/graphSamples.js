/**
 * Sample graphs. Deliberately mixed-type — the renderer has no idea what an
 * Account or an Opportunity is, it only sees "type" strings it colours by
 * order of appearance.
 */
export const MIXED_CRM = {
    version: '1.0',
    options: { focusNodeId: 'a1' },
    nodes: [
        { id: 'a1', label: 'Northwind Group', type: 'Account' },
        { id: 'a2', label: 'Northwind UK', type: 'Account' },
        { id: 'a3', label: 'Northwind DACH', type: 'Account' },
        { id: 'a4', label: 'Northwind Nordics', type: 'Account' },
        { id: 'a5', label: 'Contoso Ltd', type: 'Account' },

        { id: 'c1', label: 'Dana Whitfield', type: 'Contact' },
        { id: 'c2', label: 'Marcus Feld', type: 'Contact' },
        { id: 'c3', label: 'Priya Raman', type: 'Contact' },
        { id: 'c4', label: 'Otto Lindqvist', type: 'Contact' },
        { id: 'c5', label: 'Sara Beaumont', type: 'Contact' },

        { id: 'o1', label: 'Platform Renewal', type: 'Opportunity' },
        { id: 'o2', label: 'DACH Expansion', type: 'Opportunity' },
        { id: 'o3', label: 'Nordics Pilot', type: 'Opportunity' },
        { id: 'o4', label: 'Support Upgrade', type: 'Opportunity' },

        { id: 'p1', label: 'Core Licence', type: 'Product' },
        { id: 'p2', label: 'Analytics Add-on', type: 'Product' },
        { id: 'p3', label: 'Premier Support', type: 'Product' },
        { id: 'p4', label: 'Data Connector', type: 'Product' },

        { id: 's1', label: 'MSA 2024', type: 'Contract' },
        { id: 's2', label: 'DPA Addendum', type: 'Contract' }
    ],
    edges: [
        { id: 'e1', source: 'a1', target: 'a2', label: '100%' },
        { id: 'e2', source: 'a1', target: 'a3', label: '75%' },
        { id: 'e3', source: 'a1', target: 'a4', label: '60%' },
        { id: 'e4', source: 'a1', target: 'a5', label: '20%', style: 'dashed' },

        { id: 'e5', source: 'a2', target: 'c1' },
        { id: 'e6', source: 'a2', target: 'c2' },
        { id: 'e7', source: 'a3', target: 'c3' },
        { id: 'e8', source: 'a4', target: 'c4' },
        { id: 'e9', source: 'a5', target: 'c5' },

        { id: 'e10', source: 'a2', target: 'o1' },
        { id: 'e11', source: 'a3', target: 'o2' },
        { id: 'e12', source: 'a4', target: 'o3' },
        { id: 'e13', source: 'a2', target: 'o4' },

        { id: 'e14', source: 'o1', target: 'p1', label: '250 seats' },
        { id: 'e15', source: 'o1', target: 'p2' },
        { id: 'e16', source: 'o2', target: 'p1', label: '80 seats' },
        { id: 'e17', source: 'o3', target: 'p4' },
        { id: 'e18', source: 'o4', target: 'p3' },

        { id: 'e19', source: 'a1', target: 's1' },
        { id: 'e20', source: 's1', target: 's2' },
        { id: 'e21', source: 'c1', target: 'o1', style: 'dashed' },
        { id: 'e22', source: 'c3', target: 'o2', style: 'dashed' }
    ]
};

export const SIMPLE_TREE = {
    version: '1.0',
    nodes: [
        { id: 'r', label: 'Parent Co', type: 'Account' },
        { id: 'x', label: 'Sub A', type: 'Account' },
        { id: 'y', label: 'Sub B', type: 'Account' },
        { id: 'z', label: 'Sub C', type: 'Account' },
        { id: 'p', label: 'Jane Doe', type: 'Contact' },
        { id: 'q', label: 'Ali Hassan', type: 'Contact' }
    ],
    edges: [
        { source: 'r', target: 'x', label: '100%' },
        { source: 'r', target: 'y', label: '51%' },
        { source: 'r', target: 'z', label: '30%', style: 'dashed' },
        { source: 'x', target: 'p' },
        { source: 'y', target: 'q' }
    ]
};
