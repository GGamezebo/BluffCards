// Last file of the test bundle: the verdict over all tests.
for (var f = 0; f < failures.length; f++) console.log('[FAIL] ' + failures[f]);
console.log('[rules] ' + checks + ' checks, ' + failures.length + ' failures');
if (failures.length > 0) process.exit(1);
