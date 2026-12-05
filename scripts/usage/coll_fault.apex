try {
    Flow.Interview fi = Flow.Interview.createInterview('MB_Collections_Create_Plans_Test', new Map<String, Object>());
    fi.start();
    System.debug('FLOWRESULT OK');
} catch (Exception e) {
    System.debug('FLOWRESULT ' + e.getTypeName() + ': ' + e.getMessage());
}
