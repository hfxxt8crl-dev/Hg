#import "DolphyPythonRuntime.h"
#import <Python/Python.h>

static BOOL DolphyPythonStarted = NO;
static dispatch_queue_t DolphyPythonQueue;

static NSError *DolphyPythonError(NSString *message) {
    return [NSError errorWithDomain:@"com.dolphy.python" code:1
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

@implementation DolphyPythonRuntime

+ (void)initialize {
    if (self == [DolphyPythonRuntime class]) {
        DolphyPythonQueue = dispatch_queue_create("com.dolphy.python.runtime", DISPATCH_QUEUE_SERIAL);
    }
}

+ (BOOL)isRunning { return DolphyPythonStarted; }

+ (BOOL)startWithError:(NSError **)error {
    __block BOOL success = NO;
    __block NSError *failure = nil;
    dispatch_sync(DolphyPythonQueue, ^{
        if (DolphyPythonStarted) { success = YES; return; }

        NSString *resource = NSBundle.mainBundle.resourcePath ?: @"";
        NSString *pythonRoot = [resource stringByAppendingPathComponent:@"Python"];
        NSString *pythonHome = [pythonRoot stringByAppendingPathComponent:@"python"];
        NSString *appPath = [pythonRoot stringByAppendingPathComponent:@"app"];
        NSString *packagesPath = [resource stringByAppendingPathComponent:@"app_packages"];
        if (![NSFileManager.defaultManager fileExistsAtPath:pythonHome]) {
            failure = DolphyPythonError(@"Embedded Python runtime files are missing. Rebuild with the Python preparation step.");
            return;
        }

        PyPreConfig preconfig;
        PyPreConfig_InitPythonConfig(&preconfig);
        preconfig.utf8_mode = 1;
        PyStatus status = Py_PreInitialize(&preconfig);
        if (PyStatus_Exception(status)) {
            failure = DolphyPythonError(@"Python pre-initialization failed.");
            return;
        }

        PyConfig config;
        PyConfig_InitPythonConfig(&config);
        config.buffered_stdio = 0;
        config.write_bytecode = 0;
        config.install_signal_handlers = 0;
        status = PyConfig_SetBytesString(&config, &config.home, pythonHome.UTF8String);
        if (!PyStatus_Exception(status)) status = PyConfig_Read(&config);
        if (!PyStatus_Exception(status)) {
            wchar_t *app = Py_DecodeLocale(appPath.UTF8String, NULL);
            wchar_t *packages = Py_DecodeLocale(packagesPath.UTF8String, NULL);
            if (app) { status = PyWideStringList_Append(&config.module_search_paths, app); PyMem_RawFree(app); }
            if (!PyStatus_Exception(status) && packages) {
                status = PyWideStringList_Append(&config.module_search_paths, packages);
            }
            if (packages) PyMem_RawFree(packages);
        }
        if (!PyStatus_Exception(status)) status = Py_InitializeFromConfig(&config);
        PyConfig_Clear(&config);
        if (PyStatus_Exception(status)) {
            failure = DolphyPythonError(@"Python initialization failed. Check the embedded Python framework and standard library.");
            return;
        }
        DolphyPythonStarted = YES;
        PyEval_SaveThread();
        success = YES;
    });
    if (error) *error = failure;
    return success;
}

+ (NSString *)runSource:(NSString *)source error:(NSError **)error {
    NSError *startError = nil;
    if (![self startWithError:&startError]) {
        if (error) *error = startError;
        return @"";
    }

    __block NSString *output = @"";
    __block NSError *failure = nil;
    dispatch_sync(DolphyPythonQueue, ^{
        PyGILState_STATE gil = PyGILState_Ensure();
        const char *capture =
            "import io, sys\n"
            "_dolphy_out = io.StringIO()\n"
            "_dolphy_err = io.StringIO()\n"
            "_dolphy_oldout, _dolphy_olderr = sys.stdout, sys.stderr\n"
            "sys.stdout, sys.stderr = _dolphy_out, _dolphy_err\n";
        PyRun_SimpleString(capture);
        PyObject *mainModule = PyImport_AddModule("__main__");
        PyObject *globals = PyModule_GetDict(mainModule);
        PyObject *code = Py_CompileString(source.UTF8String, "<DolphyPlugin>", Py_file_input);
        if (!code) {
            PyErr_Clear();
            failure = DolphyPythonError(@"Python syntax or compilation error.");
        } else {
            PyObject *result = PyEval_EvalCode(code, globals, globals);
            Py_DECREF(code);
            if (!result) {
                PyErr_Clear();
                failure = DolphyPythonError(@"Python plugin raised an exception.");
            } else {
                Py_DECREF(result);
            }
        }
        PyRun_SimpleString("sys.stdout, sys.stderr = _dolphy_oldout, _dolphy_olderr");
        PyObject *out = PyRun_String("_dolphy_out.getvalue() + _dolphy_err.getvalue()", Py_eval_input, globals, globals);
        if (out) {
            const char *utf8 = PyUnicode_AsUTF8(out);
            if (utf8) output = [NSString stringWithUTF8String:utf8] ?: @"";
            Py_DECREF(out);
        }
        PyGILState_Release(gil);
    });
    if (error) *error = failure;
    return output;
}

@end
