'use strict';

  /* ================================================================
     SECTION 1: CONFIGURATION & CONSTANTS
     ================================================================ */

  const SALT = '__supa__';
  const ENC_URL = 'X19zdXBhX19odHRwczovL2FsZXRkYnl6dXRsaHV2eGd5bmVhLnN1cGFiYXNlLmNv';
  const ENC_KEY = 'X19zdXBhX19zYl9wdWJsaXNoYWJsZV9XUFh5RVVCbzhycFB6R2xYVjZNWUlnX0J2eEF0cTBJ';
  const ENC_INVOICES_TABLE = btoa(SALT + 'invoices');
  const ENC_USERS_TABLE = btoa(SALT + 'users');

  const DEV_PHONE_DEFAULT = atob('X19kZXZfXzAxMTQyOTc3Nzkw').replace('__dev__', '');
  const DEV_PASS_DEFAULT = atob('X19kZXZfXzAxNDI5Nzc3OTA=').replace('__dev__', '');
