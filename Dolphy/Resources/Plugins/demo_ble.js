/* DOLPHY {"name":"ble_ping","version":"1.0","summary":"Advertise a one-off Fast Pair payload"} */
function main() {
    dolphyBleAdvertise("Fast Pair demo", "Dolphy");
    console.log("advertising Fast Pair demo payload");
}
