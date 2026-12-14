# Adds "one order per location group" to Create_Order_on_Closed_Won: count the synced quote's location groups and pass
# orderCreationMethod = CreateOrderByGroup when there are any (else CreateSingleOrder, the action's default).
import sys, re
p = sys.argv[1]; s = open(p).read()
if 'Get_Location_Groups' in s:
    print('ALREADY PATCHED'); sys.exit(0)
m = re.search(r'<recordLookups>\s*<name>Get_Quote_Line_Items</name>.*?</recordLookups>', s, re.S)
blk = m.group(0)
old_conn = re.search(r'<connector>\s*<targetReference>Create_Order</targetReference>\s*</connector>', blk).group(0)
s = s.replace(blk, blk.replace(old_conn, '<connector>\n            <targetReference>Get_Location_Groups</targetReference>\n        </connector>'))
lookup = '''<recordLookups>
        <name>Get_Location_Groups</name>
        <label>Get Location Groups</label>
        <locationX>0</locationX>
        <locationY>0</locationY>
        <assignNullValuesIfNoRecordsFound>false</assignNullValuesIfNoRecordsFound>
        <connector>
            <targetReference>Count_Location_Groups</targetReference>
        </connector>
        <filterLogic>and</filterLogic>
        <filters>
            <field>QuoteId</field>
            <operator>EqualTo</operator>
            <value>
                <elementReference>Get_Synced_Quote.Id</elementReference>
            </value>
        </filters>
        <filters>
            <field>Location_Account__c</field>
            <operator>IsNull</operator>
            <value>
                <booleanValue>false</booleanValue>
            </value>
        </filters>
        <getFirstRecordOnly>false</getFirstRecordOnly>
        <object>QuoteLineGroup</object>
        <queriedFields>Id</queriedFields>
        <storeOutputAutomatically>true</storeOutputAutomatically>
    </recordLookups>
    '''
i = s.find('<recordLookups>'); s = s[:i] + lookup + s[i:]
assign = '''<assignments>
        <name>Count_Location_Groups</name>
        <label>Count Location Groups</label>
        <locationX>0</locationX>
        <locationY>0</locationY>
        <assignmentItems>
            <assignToReference>varLocationGroupCount</assignToReference>
            <operator>AssignCount</operator>
            <value>
                <elementReference>Get_Location_Groups</elementReference>
            </value>
        </assignmentItems>
        <connector>
            <targetReference>Create_Order</targetReference>
        </connector>
    </assignments>
    '''
i = s.find('<assignments>'); s = s[:i] + assign + s[i:]
formula = '''<formulas>
        <name>fmlOrderCreationMethod</name>
        <dataType>String</dataType>
        <expression>IF({!varLocationGroupCount} &gt; 0, &quot;CreateOrderByGroup&quot;, &quot;CreateSingleOrder&quot;)</expression>
    </formulas>
    '''
i = s.find('<formulas>'); s = s[:i] + formula + s[i:]
var = '''<variables>
        <name>varLocationGroupCount</name>
        <dataType>Number</dataType>
        <isCollection>false</isCollection>
        <isInput>false</isInput>
        <isOutput>false</isOutput>
        <scale>0</scale>
        <value>
            <numberValue>0.0</numberValue>
        </value>
    </variables>
    '''
i = s.find('<variables>'); s = s[:i] + var + s[i:]
a = re.search(r'<actionCalls>\s*<name>Create_Order</name>.*?</actionCalls>', s, re.S).group(0)
q = re.search(r'<inputParameters>\s*<name>quoteId</name>.*?</inputParameters>', a, re.S).group(0)
newp = q + '''
        <inputParameters>
            <name>orderCreationMethod</name>
            <value>
                <elementReference>fmlOrderCreationMethod</elementReference>
            </value>
        </inputParameters>'''
s = s.replace(a, a.replace(q, newp))
open(p, 'w').write(s); print('PATCHED')
