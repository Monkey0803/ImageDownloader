// CI uses the locked npm dependency. Keep an explicit override for SDK comparisons.
module.exports = require(process.env.ARKTS_TEST_TYPESCRIPT || 'typescript');
