# Admin Reports Navigation Fix — v71

समस्या: Admin menu में `Reports & Revenue` चुनने पर navigation handler `loadAdminSection('bookings')` चला रहा था। इससे Finance Report component (`page === 'reports'`) खुलने के बजाय booking list खुलती थी।

सुधार: Reports menu के लिए अलग branch जोड़ी गई। यह `getAdminTaxiFinanceReport()` से secured RPC call करती है, result को `roleItems` में रखती है और `go('reports')` करती है। अन्य Admin sections का पुराना navigation जस का तस रखा गया है।

Security: RPC में `private.admin_has_permission('reports')` की server-side जाँच यथावत है। UI में menu दिखना अपने आप data access नहीं देता।
