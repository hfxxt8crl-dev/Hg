/* DOLPHY {"name":"ir_test","version":"1.0","summary":"Send a NEC power burst through the active IR transport"} */
function main() {
    var raw = [9000, 4500];
    for (var i = 0; i < 32; i++) { raw.push(560); raw.push(1690); }
    raw.push(560);
    dolphyIrSend(JSON.stringify({ name: "power", frequency: 38000, raw: raw }));
    console.log("sent NEC power via " + raw.length + " timings");
}
