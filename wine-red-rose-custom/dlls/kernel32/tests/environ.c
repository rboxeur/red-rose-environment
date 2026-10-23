/*
 * Unit test suite for environment functions.
 *
 * Copyright 2002 Dmitry Timoshkov
 *
 * This library is free software; you can redistribute it and/or
 * modify it under the terms of the GNU Lesser General Public
 * License as published by the Free Software Foundation; either
 * version 2.1 of the License, or (at your option) any later version.
 *
 * This library is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
 * Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public
 * License along with this library; if not, write to the Free Software
 * Foundation, Inc., 51 Franklin St, Fifth Floor, Boston, MA 02110-1301, USA
 */

#include <stdarg.h>

#include "wine/test.h"
#include "windef.h"
#include "winbase.h"
#include "winerror.h"
#include "winnls.h"
#include "winuser.h"
#include "winternl.h"

static CHAR string[MAX_PATH];
#define ok_w(res, format, szString) \
\
    WideCharToMultiByte(CP_ACP, 0, szString, -1, string, MAX_PATH, NULL, NULL); \
    ok(res, format, string);

static BOOL (WINAPI *pGetComputerNameExA)(COMPUTER_NAME_FORMAT,LPSTR,LPDWORD);
static BOOL (WINAPI *pGetComputerNameExW)(COMPUTER_NAME_FORMAT,LPWSTR,LPDWORD);
static BOOL (WINAPI *pGetUserProfileDirectoryA)(HANDLE,LPSTR,LPDWORD);
static BOOL (WINAPI *pSetEnvironmentStringsW)(WCHAR *);

static void init_functionpointers(void)
{
    HMODULE hkernel32 = GetModuleHandleA("kernel32.dll");
    HMODULE huserenv = LoadLibraryA("userenv.dll");

    pGetComputerNameExA = (void *)GetProcAddress(hkernel32, "GetComputerNameExA");
    pGetComputerNameExW = (void *)GetProcAddress(hkernel32, "GetComputerNameExW");
    pSetEnvironmentStringsW = (void *)GetProcAddress(hkernel32, "SetEnvironmentStringsW");
    pGetUserProfileDirectoryA = (void *)GetProcAddress(huserenv,
                                                       "GetUserProfileDirectoryA");
}

static void test_Predefined(void)
{
    char Data[1024];
    DWORD DataSize;
    char Env[sizeof(Data)];
    DWORD EnvSize;
    HANDLE Token;
    BOOL NoErr;

    /*
     * Check value of %USERPROFILE%, should be same as GetUserProfileDirectory()
     * If this fails, your test environment is probably not set up
     */
    if (pGetUserProfileDirectoryA == NULL)
    {
        skip("Skipping USERPROFILE check\n");
        return;
    }
    NoErr = OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &Token);
    ok(NoErr, "Failed to open token, error %lu\n", GetLastError());
    DataSize = sizeof(Data);
    NoErr = pGetUserProfileDirectoryA(Token, Data, &DataSize);
    ok(NoErr, "Failed to get user profile dir, error %lu\n", GetLastError());
    if (NoErr)
    {
        EnvSize = GetEnvironmentVariableA("USERPROFILE", Env, sizeof(Env));
        ok(EnvSize != 0 && EnvSize <= sizeof(Env),
           "Failed to retrieve environment variable USERPROFILE, error %lu\n",
           GetLastError());
        ok(strcmp(Data, Env) == 0,
           "USERPROFILE env var %s doesn't match GetUserProfileDirectory %s\n",
           Env, Data);
    }
    else
        skip("Skipping USERPROFILE check, can't get user profile dir\n");
    NoErr = CloseHandle(Token);
    ok(NoErr, "Failed to close token, error %lu\n", GetLastError());
}

static void test_GetSetEnvironmentVariableA(void)
{
    char buf[256];
    BOOL ret;
    DWORD ret_size;
    static const char name[] = "SomeWildName";
    static const char name_cased[] = "sOMEwILDnAME";
    static const char value[] = "SomeWildValue";

    ret = SetEnvironmentVariableA(name, value);
    ok(ret == TRUE,
       "unexpected error in SetEnvironmentVariableA, GetLastError=%ld\n",
       GetLastError());

    /* Try to retrieve the environment variable we just set */
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(name, NULL, 0);
    ok(ret_size == strlen(value) + 1,
       "should return length with terminating 0 ret_size=%ld\n", ret_size);
    ok(GetLastError() == 0xdeadbeef,
       "should not fail with zero size but GetLastError=%ld\n", GetLastError());

    lstrcpyA(buf, "foo");
    ret_size = GetEnvironmentVariableA(name, buf, lstrlenA(value));
    ok(lstrcmpA(buf, "foo") == 0, "should not touch the buffer\n");
    ok(ret_size == strlen(value) + 1,
       "should return length with terminating 0 ret_size=%ld\n", ret_size);

    lstrcpyA(buf, "foo");
    ret_size = GetEnvironmentVariableA(name, buf, lstrlenA(value) + 1);
    ok(lstrcmpA(buf, value) == 0, "should touch the buffer\n");
    ok(ret_size == strlen(value),
       "should return length without terminating 0 ret_size=%ld\n", ret_size);

    lstrcpyA(buf, "foo");
    ret_size = GetEnvironmentVariableA(name_cased, buf, lstrlenA(value) + 1);
    ok(lstrcmpA(buf, value) == 0, "should touch the buffer\n");
    ok(ret_size == strlen(value),
       "should return length without terminating 0 ret_size=%ld\n", ret_size);

    /* Remove that environment variable */
    ret = SetEnvironmentVariableA(name_cased, NULL);
    ok(ret == TRUE, "should erase existing variable\n");

    lstrcpyA(buf, "foo");
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(name, buf, lstrlenA(value) + 1);
    ok(lstrcmpA(buf, "foo") == 0, "should not touch the buffer\n");
    ok(ret_size == 0 && GetLastError() == ERROR_ENVVAR_NOT_FOUND,
       "should not find variable but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());

    /* Check behavior of SetEnvironmentVariableA(name, "") */
    ret = SetEnvironmentVariableA(name, value);
    ok(ret == TRUE,
       "unexpected error in SetEnvironmentVariableA, GetLastError=%ld\n",
       GetLastError());

    lstrcpyA(buf, "foo");
    ret_size = GetEnvironmentVariableA(name_cased, buf, lstrlenA(value) + 1);
    ok(lstrcmpA(buf, value) == 0, "should touch the buffer\n");
    ok(ret_size == strlen(value),
       "should return length without terminating 0 ret_size=%ld\n", ret_size);

    ret = SetEnvironmentVariableA(name_cased, "");
    ok(ret == TRUE,
       "should not fail with empty value but GetLastError=%ld\n", GetLastError());

    lstrcpyA(buf, "foo");
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(name, buf, lstrlenA(value) + 1);
    ok(ret_size == 0 &&
       ((GetLastError() == 0xdeadbeef && lstrcmpA(buf, "") == 0) ||
        (GetLastError() == ERROR_ENVVAR_NOT_FOUND)),
       "%s should be set to \"\" (NT) or removed (Win9x) but ret_size=%ld GetLastError=%ld and buf=%s\n",
       name, ret_size, GetLastError(), buf);

    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(name, NULL, 0);
    ok(ret_size == 1 ||
       broken(ret_size == 0), /* XP */
       "should return 1 for empty string but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());
    ok(GetLastError() == 0xdeadbeef ||
       broken(GetLastError() == ERROR_MORE_DATA), /* XP */
       "should not fail with zero size but GetLastError=%ld\n", GetLastError());

    /* Test the limits */
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(NULL, NULL, 0);
    ok(ret_size == 0 && (GetLastError() == ERROR_INVALID_PARAMETER || GetLastError() == ERROR_ENVVAR_NOT_FOUND),
       "should not find variable but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());

    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(NULL, buf, lstrlenA(value) + 1);
    ok(ret_size == 0 && (GetLastError() == ERROR_INVALID_PARAMETER || GetLastError() == ERROR_ENVVAR_NOT_FOUND),
       "should not find variable but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());

    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA("", buf, lstrlenA(value) + 1);
    ok(ret_size == 0 && GetLastError() == ERROR_ENVVAR_NOT_FOUND,
       "should not find variable but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());
}

static void test_GetSetEnvironmentVariableW(void)
{
    WCHAR buf[256];
    BOOL ret;
    DWORD ret_size;
    static const WCHAR name[] = {'S','o','m','e','W','i','l','d','N','a','m','e',0};
    static const WCHAR value[] = {'S','o','m','e','W','i','l','d','V','a','l','u','e',0};
    static const WCHAR name_cased[] = {'s','O','M','E','w','I','L','D','n','A','M','E',0};
    static const WCHAR empty_strW[] = { 0 };
    static const WCHAR fooW[] = {'f','o','o',0};

    ret = SetEnvironmentVariableW(name, value);
    if (ret == FALSE && GetLastError()==ERROR_CALL_NOT_IMPLEMENTED)
    {
        /* Must be Win9x which doesn't support the Unicode functions */
        win_skip("SetEnvironmentVariableW is not implemented\n");
        return;
    }
    ok(ret == TRUE,
       "unexpected error in SetEnvironmentVariableW, GetLastError=%ld\n",
       GetLastError());

    /* Try to retrieve the environment variable we just set */
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableW(name, NULL, 0);
    ok(ret_size == lstrlenW(value) + 1,
       "should return length with terminating 0 ret_size=%ld\n",
       ret_size);
    ok(GetLastError() == 0xdeadbeef,
       "should not fail with zero size but GetLastError=%ld\n", GetLastError());

    lstrcpyW(buf, fooW);
    ret_size = GetEnvironmentVariableW(name, buf, lstrlenW(value));
    ok_w(lstrcmpW(buf, fooW) == 0 ||
         lstrlenW(buf) == 0, /* Vista */
         "Expected untouched or empty buffer, got \"%s\"\n", buf);

    ok(ret_size == lstrlenW(value) + 1,
       "should return length with terminating 0 ret_size=%ld\n", ret_size);

    lstrcpyW(buf, fooW);
    ret_size = GetEnvironmentVariableW(name, buf, lstrlenW(value) + 1);
    ok(lstrcmpW(buf, value) == 0, "should touch the buffer\n");
    ok(ret_size == lstrlenW(value),
       "should return length without terminating 0 ret_size=%ld\n", ret_size);

    lstrcpyW(buf, fooW);
    ret_size = GetEnvironmentVariableW(name_cased, buf, lstrlenW(value) + 1);
    ok(lstrcmpW(buf, value) == 0, "should touch the buffer\n");
    ok(ret_size == lstrlenW(value),
       "should return length without terminating 0 ret_size=%ld\n", ret_size);

    /* Remove that environment variable */
    ret = SetEnvironmentVariableW(name_cased, NULL);
    ok(ret == TRUE, "should erase existing variable\n");

    lstrcpyW(buf, fooW);
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableW(name, buf, lstrlenW(value) + 1);
    ok(lstrcmpW(buf, fooW) == 0, "should not touch the buffer\n");
    ok(ret_size == 0 && GetLastError() == ERROR_ENVVAR_NOT_FOUND,
       "should not find variable but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());

    /* Check behavior of SetEnvironmentVariableW(name, "") */
    ret = SetEnvironmentVariableW(name, value);
    ok(ret == TRUE,
       "unexpected error in SetEnvironmentVariableW, GetLastError=%ld\n",
       GetLastError());

    lstrcpyW(buf, fooW);
    ret_size = GetEnvironmentVariableW(name, buf, lstrlenW(value) + 1);
    ok(lstrcmpW(buf, value) == 0, "should touch the buffer\n");
    ok(ret_size == lstrlenW(value),
       "should return length without terminating 0 ret_size=%ld\n", ret_size);

    ret = SetEnvironmentVariableW(name_cased, empty_strW);
    ok(ret == TRUE, "should not fail with empty value but GetLastError=%ld\n", GetLastError());

    lstrcpyW(buf, fooW);
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableW(name, buf, lstrlenW(value) + 1);
    ok(ret_size == 0 &&
       ((GetLastError() == 0xdeadbeef && lstrcmpW(buf, empty_strW) == 0) ||
        (GetLastError() == ERROR_ENVVAR_NOT_FOUND)),
       "should be set to \"\" (NT) or removed (Win9x) but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());
    ok(lstrcmpW(buf, empty_strW) == 0, "should copy an empty string\n");

    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableW(name, NULL, 0);
    ok(ret_size == 1 ||
       broken(ret_size == 0), /* XP */
       "should return 1 for empty string but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());
    ok(GetLastError() == 0xdeadbeef ||
       broken(GetLastError() == ERROR_MORE_DATA), /* XP */
       "should not fail with zero size but GetLastError=%ld\n", GetLastError());

    /* Test the limits */
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableW(NULL, NULL, 0);
    ok(ret_size == 0 && (GetLastError() == ERROR_INVALID_PARAMETER || GetLastError() == ERROR_ENVVAR_NOT_FOUND),
       "should not find variable but ret_size=%ld GetLastError=%ld\n",
       ret_size, GetLastError());

    if (0) /* Both tests crash on Vista */
    {
        SetLastError(0xdeadbeef);
        ret_size = GetEnvironmentVariableW(NULL, buf, lstrlenW(value) + 1);
        ok(ret_size == 0 && GetLastError() == ERROR_ENVVAR_NOT_FOUND,
           "should not find variable but ret_size=%ld GetLastError=%ld\n",
           ret_size, GetLastError());

        SetLastError(0xdeadbeef);
        ret = SetEnvironmentVariableW(NULL, NULL);
        ok(ret == FALSE && (GetLastError() == ERROR_INVALID_PARAMETER || GetLastError() == ERROR_ENVVAR_NOT_FOUND),
           "should fail with NULL, NULL but ret=%d and GetLastError=%ld\n",
           ret, GetLastError());
    }
}

static void test_GetSetEnvironmentVariableAW(void)
{
    static const WCHAR nameW[] = {0x540D, 0x524D, 0};
    static const char name[] = "\x96\xBC\x91\x4F";
    static const WCHAR valueW[] = {0x5024, 0};
    static const char value[] = "\x92\x6C";
    WCHAR bufW[256];
    char buf[256];
    DWORD ret_size;
    BOOL ret;

    if (GetACP() != 932)
    {
        skip("GetACP() == %d, need 932 for A/W tests\n", GetACP());
        return;
    }

    /* Write W, read A */
    ret = SetEnvironmentVariableW(nameW, valueW);
    ok(ret == TRUE, "SetEnvironmentVariableW failed, last error %ld\n", GetLastError());

    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(name, NULL, 0);
    todo_wine ok(ret_size == lstrlenA(value) + 1, "expected ret_size %d, got %ld\n", lstrlenA(value) + 1, ret_size);
    ok(GetLastError() == 0xdeadbeef, "expected last error 0xdeadbeef, got %ld\n", GetLastError());

    lstrcpyA(buf, "foo");
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(name, buf, lstrlenA(value) + 1);
    todo_wine ok(lstrcmpA(buf, value) == 0, "expected %s, got %s\n", debugstr_a(value), debugstr_a(buf));
    todo_wine ok(ret_size == lstrlenA(value), "expected ret_size %d, got %ld\n", lstrlenA(value), ret_size);
    ok(GetLastError() == 0xdeadbeef, "expected last error 0xdeadbeef, got %ld\n", GetLastError());

    /* Write A, read A/W */
    ret = SetEnvironmentVariableA(name, value);
    ok(ret == TRUE, "SetEnvironmentVariableW failed, last error %ld\n", GetLastError());

    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(name, NULL, 0);
    todo_wine ok(ret_size == lstrlenA(value) + 1, "expected ret_size %d, got %ld\n", lstrlenA(value) + 1, ret_size);
    ok(GetLastError() == 0xdeadbeef, "expected last error 0xdeadbeef, got %ld\n", GetLastError());

    lstrcpyA(buf, "foo");
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableA(name, buf, lstrlenA(value) + 1);
    todo_wine ok(lstrcmpA(buf, value) == 0, "expected %s, got %s\n", debugstr_a(value), debugstr_a(buf));
    todo_wine ok(ret_size == lstrlenA(value), "expected ret_size %d, got %ld\n", lstrlenA(value), ret_size);
    ok(GetLastError() == 0xdeadbeef, "expected last error 0xdeadbeef, got %ld\n", GetLastError());

    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableW(nameW, NULL, 0);
    ok(ret_size == lstrlenW(valueW) + 1, "expected ret_size %d, got %ld\n", lstrlenW(valueW) + 1, ret_size);
    ok(GetLastError() == 0xdeadbeef, "expected last error 0xdeadbeef, got %ld\n", GetLastError());

    lstrcpyW(bufW, L"foo");
    SetLastError(0xdeadbeef);
    ret_size = GetEnvironmentVariableW(nameW, bufW, lstrlenW(valueW) + 1);
    ok(ret_size == lstrlenW(valueW), "expected ret_size %d, got %ld\n", lstrlenW(valueW), ret_size);
    ok(GetLastError() == 0xdeadbeef, "expected last error 0xdeadbeef, got %ld\n", GetLastError());
    ok(lstrcmpW(bufW, valueW) == 0, "expected %s, got %s\n", debugstr_w(valueW), debugstr_w(bufW));
}

static void test_ExpandEnvironmentStringsA(void)
{
    const char* value="Long long value";
    const char* not_an_env_var="%NotAnEnvVar%";
    char buf[256], buf1[256], buf2[0x8000];
    DWORD ret_size, ret_size1;

    SetEnvironmentVariableA("EnvVar", value);

    ret_size = ExpandEnvironmentStringsA(NULL, buf1, sizeof(buf1));
    ok(ret_size == 1 || ret_size == 0 /* Win9x */ || ret_size == 2 /* NT4 */,
       "ExpandEnvironmentStrings returned %ld\n", ret_size);

    /* Try to get the required buffer size 'the natural way' */
    strcpy(buf, "%EnvVar%");
    ret_size = ExpandEnvironmentStringsA(buf, NULL, 0);
    ok(ret_size == strlen(value)+1 || /* win98 */
       ret_size == (strlen(value)+1)*2 || /* NT4 */
       ret_size == strlen(value)+2 || /* win2k, XP, win2k3 */
       ret_size == 0 /* Win95 */,
       "ExpandEnvironmentStrings returned %ld instead of %d, %d or %d\n",
       ret_size, lstrlenA(value)+1, lstrlenA(value)+2, 0);

    /* Again, side-stepping the Win95 bug */
    ret_size = ExpandEnvironmentStringsA(buf, buf1, 0);
    /* v5.1.2600.2945 (XP SP2) returns len + 2 here! */
    ok(ret_size == strlen(value)+1 || ret_size == strlen(value)+2 ||
       ret_size == (strlen(value)+1)*2 /* NT4 */,
       "ExpandEnvironmentStrings returned %ld instead of %d\n",
       ret_size, lstrlenA(value)+1);

    /* Try with a buffer that's too small */
    ret_size = ExpandEnvironmentStringsA(buf, buf1, 12);
    /* v5.1.2600.2945 (XP SP2) returns len + 2 here! */
    ok(ret_size == strlen(value)+1 || ret_size == strlen(value)+2 ||
       ret_size == (strlen(value)+1)*2 /* NT4 */,
       "ExpandEnvironmentStrings returned %ld instead of %d\n",
       ret_size, lstrlenA(value)+1);

    /* Try with a buffer of just the right size */
    /* v5.1.2600.2945 (XP SP2) needs and returns len + 2 here! */
    ret_size = ExpandEnvironmentStringsA(buf, buf1, ret_size);
    ok(ret_size == strlen(value)+1 || ret_size == strlen(value)+2 ||
       ret_size == (strlen(value)+1)*2 /* NT4 */,
       "ExpandEnvironmentStrings returned %ld instead of %d\n",
       ret_size, lstrlenA(value)+1);
    ok(!strcmp(buf1, value), "ExpandEnvironmentStrings returned [%s]\n", buf1);

    /* Try with an unset environment variable */
    strcpy(buf, not_an_env_var);
    ret_size = ExpandEnvironmentStringsA(buf, buf1, sizeof(buf1));
    ok(ret_size == strlen(not_an_env_var)+1 ||
       ret_size == (strlen(not_an_env_var)+1)*2 /* NT4 */,
       "ExpandEnvironmentStrings returned %ld instead of %d\n", ret_size, lstrlenA(not_an_env_var)+1);
    ok(!strcmp(buf1, not_an_env_var), "ExpandEnvironmentStrings returned [%s]\n", buf1);

    /* test a large destination size */
    strcpy(buf, "12345");
    ret_size = ExpandEnvironmentStringsA(buf, buf2, sizeof(buf2));
    ok(!strcmp(buf, buf2), "ExpandEnvironmentStrings failed %s vs %s. ret_size = %ld\n", buf, buf2, ret_size);

    SetLastError(0xdeadbeef);
    ret_size1 = GetWindowsDirectoryA(buf1,256);
    ok ((ret_size1 >0) && (ret_size1<256), "GetWindowsDirectory Failed\n");
    ret_size = ExpandEnvironmentStringsA("%SystemRoot%",buf,sizeof(buf));
    if (ERROR_ENVVAR_NOT_FOUND != GetLastError())
    {
        ok(!strcmp(buf, buf1), "ExpandEnvironmentStrings failed %s vs %s. ret_size = %ld\n", buf, buf1, ret_size);
    }

    /* Try with a variable that references another */
    SetEnvironmentVariableA("IndirectVar", "Foo%EnvVar%Bar");
    strcpy(buf, "Indirect-%IndirectVar%-Indirect");
    strcpy(buf2, "Indirect-Foo%EnvVar%Bar-Indirect");
    ret_size = ExpandEnvironmentStringsA(buf, buf1, sizeof(buf1));
    ok(ret_size == strlen(buf2)+1 ||
       ret_size == (strlen(buf2)+1)*2 /* NT4 */,
       "ExpandEnvironmentStrings returned %ld instead of %d\n", ret_size, lstrlenA(buf2)+1);
    ok(!strcmp(buf1, buf2), "ExpandEnvironmentStrings returned [%s]\n", buf1);
    SetEnvironmentVariableA("IndirectVar", NULL);

    SetEnvironmentVariableA("EnvVar", NULL);
}

static void test_GetComputerName(void)
{
    DWORD size;
    BOOL ret;
    LPSTR name;
    LPWSTR nameW;
    DWORD error;
    int name_len;

    size = 0;
    SetLastError(0xdeadbeef);
    ret = GetComputerNameA((LPSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(!ret && error == ERROR_BUFFER_OVERFLOW, "GetComputerNameA should have failed with ERROR_BUFFER_OVERFLOW instead of %ld\n", error);

    /* Only Vista returns the computer name length as documented in the MSDN */
    if (size != 0)
    {
        size++; /* nul terminating character */
        name = HeapAlloc(GetProcessHeap(), 0, size * sizeof(name[0]));
        ok(name != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
        ret = GetComputerNameA(name, &size);
        ok(ret, "GetComputerNameA failed with error %ld\n", GetLastError());
        HeapFree(GetProcessHeap(), 0, name);
    }

    size = MAX_COMPUTERNAME_LENGTH + 1;
    name = HeapAlloc(GetProcessHeap(), 0, size * sizeof(name[0]));
    ok(name != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = GetComputerNameA(name, &size);
    ok(ret, "GetComputerNameA failed with error %ld\n", GetLastError());
    trace("computer name is \"%s\"\n", name);
    name_len = strlen(name);
    ok(size == name_len, "size should be same as length, name_len=%d, size=%ld\n", name_len, size);
    HeapFree(GetProcessHeap(), 0, name);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = GetComputerNameW((LPWSTR)0xdeadbeef, &size);
    error = GetLastError();
    if (error == ERROR_CALL_NOT_IMPLEMENTED)
        win_skip("GetComputerNameW is not implemented\n");
    else
    {
        ok(!ret && error == ERROR_BUFFER_OVERFLOW, "GetComputerNameW should have failed with ERROR_BUFFER_OVERFLOW instead of %ld\n", error);
        size++; /* nul terminating character */
        nameW = HeapAlloc(GetProcessHeap(), 0, size * sizeof(nameW[0]));
        ok(nameW != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
        ret = GetComputerNameW(nameW, &size);
        ok(ret, "GetComputerNameW failed with error %ld\n", GetLastError());
        HeapFree(GetProcessHeap(), 0, nameW);
    }
}

static void test_GetComputerNameExA(void)
{
    DWORD size;
    BOOL ret;
    LPSTR name;
    DWORD error;

    static const int MAX_COMP_NAME = 32767;

    if (!pGetComputerNameExA)
    {
        win_skip("GetComputerNameExA function not implemented\n");
        return;
    }

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExA(ComputerNameDnsDomain, (LPSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(ret == 0, "Expected 0, got %d\n", ret);
    ok(error == ERROR_MORE_DATA, "Expected ERROR_MORE_DATA, got %ld\n", error);

    /* size is not set in win2k */
    if (size == 0)
    {
        win_skip("Win2k doesn't set the size\n");
        size = MAX_COMP_NAME;
    }
    name = HeapAlloc(GetProcessHeap(), 0, size * sizeof(name[0]));
    ok(name != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = pGetComputerNameExA(ComputerNameDnsDomain, name, &size);
    ok(ret, "GetComputerNameExA(ComputerNameDnsDomain) failed with error %ld\n", GetLastError());
    trace("domain name is \"%s\"\n", name);
    HeapFree(GetProcessHeap(), 0, name);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExA(ComputerNameDnsFullyQualified, (LPSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(ret == 0, "Expected 0, got %d\n", ret);
    ok(error == ERROR_MORE_DATA, "Expected ERROR_MORE_DATA, got %ld\n", error);

    /* size is not set in win2k */
    if (size == 0)
        size = MAX_COMP_NAME;
    name = HeapAlloc(GetProcessHeap(), 0, size * sizeof(name[0]));
    ok(name != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = pGetComputerNameExA(ComputerNameDnsFullyQualified, name, &size);
    ok(ret, "GetComputerNameExA(ComputerNameDnsFullyQualified) failed with error %ld\n", GetLastError());
    trace("fully qualified hostname is \"%s\"\n", name);
    HeapFree(GetProcessHeap(), 0, name);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExA(ComputerNameDnsHostname, (LPSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(ret == 0, "Expected 0, got %d\n", ret);
    ok(error == ERROR_MORE_DATA, "Expected ERROR_MORE_DATA, got %ld\n", error);

    /* size is not set in win2k */
    if (size == 0)
        size = MAX_COMP_NAME;
    name = HeapAlloc(GetProcessHeap(), 0, size * sizeof(name[0]));
    ok(name != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = pGetComputerNameExA(ComputerNameDnsHostname, name, &size);
    ok(ret, "GetComputerNameExA(ComputerNameDnsHostname) failed with error %ld\n", GetLastError());
    trace("hostname is \"%s\"\n", name);
    HeapFree(GetProcessHeap(), 0, name);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExA(ComputerNameNetBIOS, (LPSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(ret == 0, "Expected 0, got %d\n", ret);
    ok(error == ERROR_MORE_DATA, "Expected ERROR_MORE_DATA, got %ld\n", error);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExA(ComputerNameNetBIOS, NULL, &size);
    error = GetLastError();
    ok(ret == 0, "Expected 0, got %d\n", ret);
    ok(error == ERROR_MORE_DATA, "Expected ERROR_MORE_DATA, got %ld\n", error);

    /* size is not set in win2k */
    if (size == 0)
        size = MAX_COMP_NAME;
    name = HeapAlloc(GetProcessHeap(), 0, size * sizeof(name[0]));
    ok(name != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = pGetComputerNameExA(ComputerNameNetBIOS, name, &size);
    ok(ret, "GetComputerNameExA(ComputerNameNetBIOS) failed with error %ld\n", GetLastError());
    trace("NetBIOS name is \"%s\"\n", name);
    HeapFree(GetProcessHeap(), 0, name);
}

static void test_GetComputerNameExW(void)
{
    DWORD size;
    BOOL ret;
    LPWSTR nameW;
    DWORD error;

    if (!pGetComputerNameExW)
    {
        win_skip("GetComputerNameExW function not implemented\n");
        return;
    }

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExW(ComputerNameDnsDomain, (LPWSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(!ret && error == ERROR_MORE_DATA, "GetComputerNameExW should have failed with ERROR_MORE_DATA instead of %ld\n", error);
    nameW = HeapAlloc(GetProcessHeap(), 0, size * sizeof(nameW[0]));
    ok(nameW != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = pGetComputerNameExW(ComputerNameDnsDomain, nameW, &size);
    ok(ret, "GetComputerNameExW(ComputerNameDnsDomain) failed with error %ld\n", GetLastError());
    HeapFree(GetProcessHeap(), 0, nameW);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExW(ComputerNameDnsFullyQualified, (LPWSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(!ret && error == ERROR_MORE_DATA, "GetComputerNameExW should have failed with ERROR_MORE_DATA instead of %ld\n", error);
    nameW = HeapAlloc(GetProcessHeap(), 0, size * sizeof(nameW[0]));
    ok(nameW != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = pGetComputerNameExW(ComputerNameDnsFullyQualified, nameW, &size);
    ok(ret, "GetComputerNameExW(ComputerNameDnsFullyQualified) failed with error %ld\n", GetLastError());
    HeapFree(GetProcessHeap(), 0, nameW);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExW(ComputerNameDnsHostname, (LPWSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(!ret && error == ERROR_MORE_DATA, "GetComputerNameExW should have failed with ERROR_MORE_DATA instead of %ld\n", error);
    nameW = HeapAlloc(GetProcessHeap(), 0, size * sizeof(nameW[0]));
    ok(nameW != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = pGetComputerNameExW(ComputerNameDnsHostname, nameW, &size);
    ok(ret, "GetComputerNameExW(ComputerNameDnsHostname) failed with error %ld\n", GetLastError());
    HeapFree(GetProcessHeap(), 0, nameW);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExW(ComputerNameNetBIOS, (LPWSTR)0xdeadbeef, &size);
    error = GetLastError();
    ok(!ret && error == ERROR_MORE_DATA, "GetComputerNameExW should have failed with ERROR_MORE_DATA instead of %ld\n", error);
    nameW = HeapAlloc(GetProcessHeap(), 0, size * sizeof(nameW[0]));
    ok(nameW != NULL, "HeapAlloc failed with error %ld\n", GetLastError());
    ret = pGetComputerNameExW(ComputerNameNetBIOS, nameW, &size);
    ok(ret, "GetComputerNameExW(ComputerNameNetBIOS) failed with error %ld\n", GetLastError());
    HeapFree(GetProcessHeap(), 0, nameW);

    size = 0;
    SetLastError(0xdeadbeef);
    ret = pGetComputerNameExW(ComputerNameNetBIOS, NULL, &size);
    error = GetLastError();
    ok(!ret && error == ERROR_MORE_DATA, "GetComputerNameExW should have failed with ERROR_MORE_DATA instead of %ld\n", error);
}

static BOOL cp_normalize(UINT codepage, WCHAR w[32])
{
    char a[32];
    BOOL used_default_char;
    WideCharToMultiByte(codepage, 0, w, -1, a, 32, NULL, &used_default_char);
    MultiByteToWideChar(codepage, 0, a, -1, w, 32);
    return used_default_char;
}

static BOOL is_ascii(const WCHAR *str)
{
    while (*str)
    {
        if (*str >= 0x80)
            return FALSE;
        str++;
    }
    return TRUE;
}

static void test_DnsHostnameToComputerName(void)
{
    static const WCHAR filler_w[32] = L"###############################";
    static const char filler_a[32] = "###############################";
    static const struct
    {
        const WCHAR *dns_name;
        DWORD size;
        const WCHAR *expect_name;
        DWORD expect_len;
        DWORD error;
    }
    tests[] =
    {
        { L"", -1, L"", -1, ERROR_INVALID_COMPUTERNAME },
        { L"", 0, filler_w, 0, ERROR_INVALID_COMPUTERNAME },
        { L"www.winehq.org", -1, L"WWW.WINEHQ.ORG", -1 },
        { L".winehq.org", -1, L".WINEHQ.ORG", -1, ERROR_INVALID_COMPUTERNAME },
        { L".winehq.org", 0, filler_w, 0, ERROR_INVALID_COMPUTERNAME },
        { L"https://www.winehq.org/", -1, L"HTTPS://WWW.WIN", -1 },
        { L"marvinthedepressedrobot", -1, L"MARVINTHEDEPRES", -1 },
        { L"marvin", 0, filler_w, 6, ERROR_MORE_DATA },
        { L"marvin", 1, L"", 6, ERROR_MORE_DATA },
        { L"marvin", 5, L"MARV", 6, ERROR_MORE_DATA },
        { L"marvin", 6, L"MARVI", 6, ERROR_MORE_DATA },
        { L"marvin", 7, L"MARVIN", 6 },
        { L"universit\xe4t.de", -1, L"UNIVERSIT\xc4T.DE", -1 },
        { L"qq.\x4e2d\x56fd", -1, L"QQ.\x4e2d\x56fd", -1 },
        { L"\xc2a4\xd0c0\xbc85\xc2a4.com", -1, L"\xc2a4\xd0c0\xbc85\xc2a4.COM", -1 },
        { L"\xd83d\xdca9.la", -1, L"\xd83d\xdca9.LA", -1 },
    };
    WCHAR dns_name_w[32];
    WCHAR host_name_w[32];
    WCHAR expect_name_w[32];
    char dns_name_a[32];
    char host_name_a[32];
    char expect_name_a[32];
    DWORD len, expect_len, expect_error;
    BOOL res, expect_res, used_default_char;
    RTL_OSVERSIONINFOEXW win_ver;
    BOOL is_win11;
    WCHAR *dot;
    int i;

    /* Windows crashes if any of the arguments is null */
    len = MAX_COMPUTERNAME_LENGTH + 1;
    if (0) DnsHostnameToComputerNameExW(NULL, host_name_w, &len);
    if (0) DnsHostnameToComputerNameW(NULL, host_name_w, &len);
    if (0) DnsHostnameToComputerNameA(NULL, host_name_a, &len);
    if (0) DnsHostnameToComputerNameExW(L"marvin", NULL, &len);
    if (0) DnsHostnameToComputerNameW(L"marvin", NULL, &len);
    if (0) DnsHostnameToComputerNameA("marvin", NULL, &len);
    if (0) DnsHostnameToComputerNameExW(L"marvin", host_name_w, NULL);
    if (0) DnsHostnameToComputerNameW(L"marvin", host_name_w, NULL);
    if (0) DnsHostnameToComputerNameA("marvin", host_name_a, NULL);

    win_ver.dwOSVersionInfoSize = sizeof(win_ver);
    RtlGetVersion(&win_ver);
    is_win11 = (win_ver.dwMajorVersion == 10 && win_ver.dwBuildNumber >= 22000);
    if (is_win11)
        win_skip("DnsHostnameToComputerName[AW] turns non-ASCII characters into random garbage on Windows 11\n");

    for (i = 0; i < ARRAY_SIZE(tests); i++)
    {
        winetest_push_context("%d", i);

        winetest_push_context("DnsHostnameToComputerNameExW");
        if (tests[i].size < wcslen(tests[i].dns_name))
        {
            wcscpy(expect_name_w, filler_w);
            expect_len = wcslen(tests[i].dns_name);
            expect_res = FALSE;
            expect_error = ERROR_MORE_DATA;
        }
        else
        {
            wcscpy(expect_name_w, tests[i].expect_name);
            expect_len = tests[i].expect_len != -1 ? tests[i].expect_len : wcslen(expect_name_w);
            expect_res = TRUE;
            expect_error = 0xdeadbeef;
        }
        wcscpy(host_name_w, filler_w);
        SetLastError(0xdeadbeef);
        len = tests[i].size != -1 ? tests[i].size : ARRAY_SIZE(host_name_w);
        res = DnsHostnameToComputerNameExW(tests[i].dns_name, host_name_w, &len);
        ok(res == expect_res, "returned %u, expected %u\n", res, expect_res);
        ok(GetLastError() == expect_error, "expected error %lu, got %lu\n", expect_error, GetLastError());
        ok(!wcscmp(host_name_w, expect_name_w),
           "expected %s, got %s\n", debugstr_w(expect_name_w), debugstr_w(host_name_w));
        ok(len == expect_len, "expected length %lu got length %lu\n", expect_len, len);
        winetest_pop_context();

        winetest_push_context("DnsHostnameToComputerNameW");
        wcscpy(expect_name_w, tests[i].expect_name);
        if ((dot = wcschr(expect_name_w, '.'))) *dot = 0;
        used_default_char = cp_normalize(CP_OEMCP, expect_name_w);
        if (tests[i].error || used_default_char)
        {
            wcscpy(expect_name_w, filler_w);
            expect_len = tests[i].expect_len != -1 ? tests[i].expect_len : ARRAY_SIZE(host_name_w);
            expect_res = FALSE;
            expect_error = tests[i].error ? tests[i].error : ERROR_INVALID_COMPUTERNAME;
        }
        else
        {
            expect_len = wcslen(expect_name_w);
            expect_res = TRUE;
            expect_error = 0xdeadbeef;
        }
        wcscpy(host_name_w, filler_w);
        SetLastError(0xdeadbeef);
        len = tests[i].size != -1 ? tests[i].size : ARRAY_SIZE(host_name_w);
        res = DnsHostnameToComputerNameW(tests[i].dns_name, host_name_w, &len);
        ok(res == expect_res, "returned %u, expected %u\n", res, expect_res);
        ok(GetLastError() == expect_error, "expected error %lu, got %lu\n", expect_error, GetLastError());
        ok(!wcscmp(host_name_w, expect_name_w) || broken(is_win11 && !is_ascii(tests[i].expect_name)),
           "expected %s, got %s\n", debugstr_w(expect_name_w), debugstr_w(host_name_w));
        ok(len == expect_len, "expected length %lu got length %lu\n", expect_len, len);
        winetest_pop_context();

        winetest_push_context("DnsHostnameToComputerNameA");
        wcscpy(expect_name_w, tests[i].expect_name);
        cp_normalize(CP_ACP, expect_name_w);
        if ((dot = wcschr(expect_name_w, '.'))) *dot = 0;
        used_default_char = cp_normalize(CP_OEMCP, expect_name_w);
        if (tests[i].error == ERROR_MORE_DATA)
        {
            if (tests[i].size)
            {
                WideCharToMultiByte(CP_ACP, 0, expect_name_w, -1, expect_name_a, sizeof(expect_name_a), NULL, NULL);
                expect_len = strlen(expect_name_a) + 1;
            }
            else
            {
                strcpy(expect_name_a, filler_a);
                expect_len = 0;
            }
            expect_res = FALSE;
            expect_error = ERROR_MORE_DATA;
        }
        else if (tests[i].error || used_default_char)
        {
            strcpy(expect_name_a, filler_a);
            expect_len = tests[i].expect_len != -1 ? tests[i].expect_len : sizeof(host_name_a);
            expect_res = FALSE;
            expect_error = ERROR_INVALID_COMPUTERNAME;
        }
        else
        {
            WideCharToMultiByte(CP_ACP, 0, expect_name_w, -1, expect_name_a, sizeof(expect_name_a), NULL, NULL);
            expect_len = strlen(expect_name_a);
            expect_res = TRUE;
            expect_error = 0xdeadbeef;
        }
        WideCharToMultiByte(CP_ACP, 0, tests[i].dns_name, -1, dns_name_a, sizeof(dns_name_a), NULL, NULL);
        strcpy(host_name_a, filler_a);
        SetLastError(0xdeadbeef);
        len = tests[i].size != -1 ? tests[i].size : sizeof(host_name_a);
        res = DnsHostnameToComputerNameA(dns_name_a, host_name_a, &len);
        ok(res == expect_res, "returned %u, expected %u\n", res, expect_res);
        ok(GetLastError() == expect_error, "expected error %lu, got %lu\n", expect_error, GetLastError());
        todo_wine_if(tests[i].error == ERROR_MORE_DATA && tests[i].size)
        {
            ok(!strcmp(host_name_a, expect_name_a) || broken(is_win11 && !is_ascii(tests[i].expect_name)),
               "expected %s, got %s\n", debugstr_a(expect_name_a), debugstr_a(host_name_a));
        }
        todo_wine_if(tests[i].error == ERROR_MORE_DATA)
            ok(len == expect_len, "expected length %lu got length %lu\n", expect_len, len);
        winetest_pop_context();

        winetest_pop_context();
    }

    for (i = 0; i < 0x10000; i++)
    {
        swprintf(dns_name_w, ARRAY_SIZE(dns_name_w), L"A%lcZ", i);
        WideCharToMultiByte(CP_ACP, 0, dns_name_w, -1, dns_name_a, sizeof(dns_name_a), NULL, NULL);

        winetest_push_context("DnsHostnameToComputerNameExW %04X %s", i, debugstr_w(dns_name_w));
        wcscpy(expect_name_w, dns_name_w);
        CharUpperW(expect_name_w);
        expect_len = wcslen(expect_name_w);
        wcscpy(host_name_w, filler_w);
        SetLastError(0xdeadbeef);
        len = ARRAY_SIZE(host_name_w);
        res = DnsHostnameToComputerNameExW(dns_name_w, host_name_w, &len);
        ok(res, "failed\n");
        ok(GetLastError() == 0xdeadbeef, "expected error 0xdeadbeef, got %lu\n", GetLastError());
        ok(!wcscmp(host_name_w, expect_name_w), "expected %s, got %s\n", debugstr_w(expect_name_w), debugstr_w(host_name_w));
        ok(len == expect_len, "expected length %lu got length %lu\n", expect_len, len);
        winetest_pop_context();

        if (is_win11 && i >= 0x80)
            continue;

        winetest_push_context("DnsHostnameToComputerNameW %04X %s", i, debugstr_w(dns_name_w));
        wcscpy(expect_name_w, dns_name_w);
        if ((dot = wcschr(expect_name_w, '.'))) *dot = 0;
        used_default_char = cp_normalize(CP_OEMCP, expect_name_w);
        if (!used_default_char || (i >= HIGH_SURROGATE_START && i <= LOW_SURROGATE_END && GetOEMCP() == CP_UTF8))
        {
            CharUpperW(expect_name_w);
            used_default_char = cp_normalize(CP_OEMCP, expect_name_w);
        }
        if (!used_default_char)
        {
            expect_len = wcslen(expect_name_w);
            expect_res = TRUE;
            expect_error = 0xdeadbeef;
        }
        else
        {
            wcscpy(expect_name_w, filler_w);
            expect_len = ARRAY_SIZE(host_name_w);
            expect_res = FALSE;
            expect_error = ERROR_INVALID_COMPUTERNAME;
        }
        wcscpy(host_name_w, filler_w);
        SetLastError(0xdeadbeef);
        len = ARRAY_SIZE(host_name_w);
        res = DnsHostnameToComputerNameW(dns_name_w, host_name_w, &len);
        todo_wine_if(i >= HIGH_SURROGATE_START && i <= LOW_SURROGATE_END && GetOEMCP() == CP_UTF8)
        {
            ok(res == expect_res, "returned %u, expected %u\n", res, expect_res);
            ok(GetLastError() == expect_error, "expected error %lu, got %lu\n", expect_error, GetLastError());
            ok(!wcscmp(host_name_w, expect_name_w), "expected %s, got %s\n", debugstr_w(expect_name_w), debugstr_w(host_name_w));
            ok(len == expect_len, "expected length %lu got length %lu\n", expect_len, len);
        }
        winetest_pop_context();

        winetest_push_context("DnsHostnameToComputerNameA %04X %s", i, debugstr_a(dns_name_a));
        MultiByteToWideChar(CP_ACP, 0, dns_name_a, -1, expect_name_w, ARRAY_SIZE(expect_name_w));
        if ((dot = wcschr(expect_name_w, '.'))) *dot = 0;
        used_default_char = cp_normalize(CP_OEMCP, expect_name_w);
        if (!used_default_char)
        {
            CharUpperW(expect_name_w);
            used_default_char = cp_normalize(CP_OEMCP, expect_name_w);
        }
        if (!used_default_char)
        {
            WideCharToMultiByte(CP_ACP, 0, expect_name_w, -1, expect_name_a, sizeof(expect_name_a), NULL, NULL);
            expect_len = strlen(expect_name_a);
            expect_res = TRUE;
            expect_error = 0xdeadbeef;
        }
        else
        {
            strcpy(expect_name_a, filler_a);
            expect_len = sizeof(host_name_a);
            expect_res = FALSE;
            expect_error = ERROR_INVALID_COMPUTERNAME;
        }
        strcpy(host_name_a, filler_a);
        SetLastError(0xdeadbeef);
        len = sizeof(host_name_a);
        res = DnsHostnameToComputerNameA(dns_name_a, host_name_a, &len);
        ok(res == expect_res, "returned %u, expected %u\n", res, expect_res);
        ok(GetLastError() == expect_error, "expected error %lu, got %lu\n", expect_error, GetLastError());
        ok(!strcmp(host_name_a, expect_name_a), "expected %s, got %s\n", debugstr_a(expect_name_a), debugstr_a(host_name_a));
        ok(len == expect_len, "expected length %lu got length %lu\n", expect_len, len);
        winetest_pop_context();
    }
}

static void test_GetEnvironmentStringsW(void)
{
    PWCHAR env1;
    PWCHAR env2;

    env1 = GetEnvironmentStringsW();
    env2 = GetEnvironmentStringsW();
    ok(env1 != env2 ||
       broken(env1 == env2), /* NT <= 5.1 */
       "should return different copies\n");
    FreeEnvironmentStringsW(env1);
    FreeEnvironmentStringsW(env2);
}

#define copy_string(dst, src) memcpy(dst, src, sizeof(src))

static void check_env_var_(int line, const char *var, const char *value)
{
    char buffer[20];
    DWORD size = GetEnvironmentVariableA(var, buffer, sizeof(buffer));
    if (value)
    {
        ok_(__FILE__, line)(size == strlen(value), "wrong size %lu\n", size);
        ok_(__FILE__, line)(!strcmp(buffer, value), "wrong value %s\n", debugstr_a(buffer));
    }
    else
    {
        ok_(__FILE__, line)(!size, "wrong size %lu\n", size);
        ok_(__FILE__, line)(GetLastError() == ERROR_ENVVAR_NOT_FOUND, "got error %lu\n", GetLastError());
    }
}
#define check_env_var(a, b) check_env_var_(__LINE__, a, b)

static void test_SetEnvironmentStrings(void)
{
    static const WCHAR testenv[] = L"testenv1=unus\0testenv3=tres\0";
    WCHAR env[200];
    WCHAR *old_env;
    BOOL ret;

    if (!pSetEnvironmentStringsW)
    {
        win_skip("SetEnvironmentStringsW() is not available\n");
        return;
    }

    ret = SetEnvironmentVariableA("testenv1", "heis");
    ok(ret, "got error %lu\n", GetLastError());
    ret = SetEnvironmentVariableA("testenv2", "dyo");
    ok(ret, "got error %lu\n", GetLastError());

    old_env = GetEnvironmentStringsW();

    memcpy(env, testenv, sizeof(testenv));
    ret = pSetEnvironmentStringsW(env);
    ok(ret, "got error %lu\n", GetLastError());
    ok(!memcmp(env, testenv, sizeof(testenv)), "input parameter should not be changed\n");

    check_env_var("testenv1", "unus");
    check_env_var("testenv2", NULL);
    check_env_var("testenv3", "tres");
    check_env_var("PATH", NULL);

    ret = pSetEnvironmentStringsW(old_env);
    ok(ret, "got error %lu\n", GetLastError());

    check_env_var("testenv1", "heis");
    check_env_var("testenv2", "dyo");
    check_env_var("testenv3", NULL);

    SetEnvironmentVariableA("testenv1", NULL);
    SetEnvironmentVariableA("testenv2", NULL);

    copy_string(env, L"testenv\0");
    SetLastError(0xdeadbeef);
    ret = pSetEnvironmentStringsW(env);
    ok(!ret, "expected failure\n");
    ok(GetLastError() == ERROR_INVALID_PARAMETER, "got error %lu\n", GetLastError());

    copy_string(env, L"=unus\0");
    SetLastError(0xdeadbeef);
    ret = pSetEnvironmentStringsW(env);
    ok(!ret, "expected failure\n");
    ok(GetLastError() == ERROR_INVALID_PARAMETER, "got error %lu\n", GetLastError());

    copy_string(env, L"one=two=three four=five\0");
    ret = pSetEnvironmentStringsW(env);
    ok(ret, "got error %lu\n", GetLastError());

    check_env_var("one", "two=three four=five");

    ret = pSetEnvironmentStringsW(old_env);
    ok(ret, "got error %lu\n", GetLastError());
    ret = FreeEnvironmentStringsW(old_env);
    ok(ret, "got error %lu\n", GetLastError());
}

START_TEST(environ)
{
    init_functionpointers();

    trace("CP_ACP is %u, CP_OEMCP is %u\n", GetACP(), GetOEMCP());

    test_Predefined();
    test_GetSetEnvironmentVariableA();
    test_GetSetEnvironmentVariableW();
    test_GetSetEnvironmentVariableAW();
    test_ExpandEnvironmentStringsA();
    test_GetComputerName();
    test_GetComputerNameExA();
    test_GetComputerNameExW();
    test_DnsHostnameToComputerName();
    test_GetEnvironmentStringsW();
    test_SetEnvironmentStrings();
}
