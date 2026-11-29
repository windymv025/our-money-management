/// Outside the web there is no `window.ourMoneyUpdate`: does nothing.
void installWebUpdateStub() {}

/// How many times the stub was called: always 0 outside the web.
int get webUpdateStubCalls => 0;
