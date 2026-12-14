/**
 * Add Locations: the franchises and locations under the quote's account, down the hierarchy (Corporate > Region >
 * Franchise > Location, up to 4 levels below); regions are never listed. A Corporate quote lists its franchises and
 * locations, a Region quote the franchises and locations under it, a Franchise quote its locations, a Location quote
 * only itself. Franchises come first.
 * Each returned account's Site (in memory only, never saved) holds where it sits, e.g. "West Region > Franchise A",
 * for the picker's "Under" column.
 */
public with sharing class MbLocationsUnder {
    /** Levels a rep can quote as a location group: franchises and locations (regions are never listed). */
    public static final Set<String> PICKABLE = new Set<String>{ 'Franchisee', 'Franchise', 'Location' };

    public class Request {
        @InvocableVariable(label='Account Id' required=true)
        public String accountId;
    }

    public class Result {
        @InvocableVariable(label='Locations')
        public List<Account> locations = new List<Account>();
    }

    @InvocableMethod(label='Locations under an account' category='Quote'
        description='Location accounts under the given account in the hierarchy, with their path in Site.')
    public static List<Result> find(List<Request> requests) {
        List<Result> out = new List<Result>();
        for (Request r : requests) {
            Result res = new Result();
            if (String.isNotBlank(r.accountId)) res.locations = under(Id.valueOf(r.accountId));
            out.add(res);
        }
        return out;
    }

    public static List<Account> under(Id accountId) {
        List<Account> rows = [
            SELECT Id, Name, BillingCity, Site, Account_Level__c, ParentId, Parent.Name, Parent.ParentId, Parent.Parent.Name,
                   Parent.Parent.ParentId, Parent.Parent.Parent.Name, Parent.Parent.Parent.ParentId
            FROM Account
            WHERE Account_Level__c IN :PICKABLE
              AND ((Id = :accountId AND Account_Level__c = 'Location') OR ParentId = :accountId OR Parent.ParentId = :accountId
                   OR Parent.Parent.ParentId = :accountId OR Parent.Parent.Parent.ParentId = :accountId)
            ORDER BY Account_Level__c, Name
            LIMIT 2000
        ];
        for (Account a : rows) {
            a.Site = path(a, accountId);
        }
        return rows;
    }

    /** Names of the accounts between the location and the quote's account, top first ("Region > Franchise"). */
    @TestVisible
    static String path(Account a, Id top) {
        List<String> up = new List<String>();
        if (a.Id != null && a.Id == top) return '';
        Account p = a.Parent;
        Id pid = a.ParentId;
        Integer guard = 0;
        while (p != null && pid != null && pid != top && guard < 4) {
            up.add(p.Name);
            pid = p.ParentId;
            p = p.Parent;
            guard++;
        }
        List<String> names = new List<String>();
        for (Integer i = up.size() - 1; i >= 0; i--) names.add(up[i]);
        String s = String.join(names, ' > ');
        return s.length() > 80 ? s.left(77) + '...' : s;
    }
}
