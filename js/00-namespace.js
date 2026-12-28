'use strict';
/* HaLak: يفصل التخزين المحلي عن أي تطبيق آخر على نفس النطاق. يجب أن يُحمَّل قبل كل السكربتات. */
(function () {
  var PREFIX = 'halak:';
  ['getItem', 'setItem', 'removeItem'].forEach(function (name) {
    var original = Storage.prototype[name];
    Storage.prototype[name] = function (key) {
      var args = Array.prototype.slice.call(arguments);
      args[0] = PREFIX + key;
      return original.apply(this, args);
    };
  });
})();
