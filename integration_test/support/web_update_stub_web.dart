import 'dart:js_interop';
import 'dart:js_interop_unsafe';

int _calls = 0;

/// Sets `window.ourMoneyUpdate` to a function that only counts its calls
/// (no reload), and resets the count.
void installWebUpdateStub() {
  _calls = 0;
  globalContext['ourMoneyUpdate'] = (() {
    _calls++;
  }).toJS;
}

/// How many times the stub was called since [installWebUpdateStub].
int get webUpdateStubCalls => _calls;
