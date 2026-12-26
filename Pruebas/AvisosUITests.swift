import XCTest

/// Usa la app como la usaría una persona y guarda una captura de cada paso.
final class AvisosUITests: XCTestCase {
    private let app = XCUIApplication()
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() {
        continueAfterFailure = true
        app.launchArguments = ["-AppleLanguages", "(es)", "-AppleLocale", "es_ES"]
    }

    private func shot(_ name: String) {
        let folder = URL(fileURLWithPath: "/tmp/capturas")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: folder.appendingPathComponent(name + ".png"))
        print("CAPTURA \(name)")
    }

    private func allow(_ name: String, timeout: TimeInterval = 8) {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            for label in ["Allow", "Permitir", "OK"] {
                let button = springboard.buttons[label]
                if button.exists {
                    shot("permiso-\(name)")
                    button.tap()
                    print("PERMISO \(name): \(label)")
                    return
                }
            }
            usleep(300_000)
        }
        print("PERMISO \(name): no lo ha pedido")
    }

    private func element(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func button(_ start: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", start)).firstMatch
    }

    func test1_FlujoCompleto() {
        app.launch()
        XCTAssertTrue(button("Grabar aviso").waitForExistence(timeout: 20), "La app no se abre")
        shot("01-vacia")

        button("Grabar aviso").tap()
        allow("microfono")
        let stop = app.buttons["Terminar de grabar"]
        XCTAssertTrue(stop.waitForExistence(timeout: 5), "No aparece la pantalla de grabar")
        sleep(3)
        shot("02-grabando")
        stop.tap()

        let name = app.textFields["Nombre (opcional)"]
        XCTAssertTrue(name.waitForExistence(timeout: 5), "No aparece el formulario")
        shot("03-formulario")
        name.tap()
        name.typeText("Ir a comprar\n")
        app.buttons["En 1 hora"].tap()
        sleep(1)
        shot("04-hora")
        button("Programar").tap()
        allow("alarmas")
        allow("notificaciones", timeout: 3)
        XCTAssertTrue(element("Ir a comprar").waitForExistence(timeout: 10), "El aviso no sale en la lista")
        sleep(1)
        shot("05-lista")
        XCTAssertFalse(element("Tus avisos no van a sonar").exists, "Dice que no tiene permiso")

        // Editar
        element("Ir a comprar").tap()
        XCTAssertTrue(button("Guardar").waitForExistence(timeout: 5), "No se abre para editar")
        app.buttons["Mañana 14:00"].tap()
        sleep(1)
        shot("06-editar")
        button("Guardar").tap()
        XCTAssertTrue(element("Mañana").waitForExistence(timeout: 5), "No cambia de día")
        sleep(1)
        shot("07-lista-manana")

        // Se conserva al cerrar
        app.terminate()
        app.launch()
        XCTAssertTrue(element("Ir a comprar").waitForExistence(timeout: 10), "Se pierde al cerrar la app")
    }

    func test2_AlarmaConLaAppCerrada() {
        app.launch()
        app.buttons["Ajustes"].tap()
        let test = button("Probar dentro de 10")
        XCTAssertTrue(test.waitForExistence(timeout: 5))
        sleep(1)
        shot("08-ajustes")
        test.tap()
        sleep(2)
        shot("09-prueba-programada")
        XCUIDevice.shared.press(.home)
        let listen = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Escuchar'")).firstMatch
        let rang = listen.waitForExistence(timeout: 25)
        print("ALARMA con botón Escuchar: \(rang)")
        sleep(1)
        shot("10-alarma")
        print("ARBOL-INICIO\n\(springboard.debugDescription)\nARBOL-FIN")
        XCTAssertTrue(rang, "No salta la alarma")
        if rang {
            listen.tap()
            let playing = app.buttons["Parar"].waitForExistence(timeout: 6)
            print("ESCUCHAR abre la app: \(app.state == .runningForeground), reproduce: \(playing)")
            shot("11-escuchar")
            XCTAssertEqual(app.state, .runningForeground, "Escuchar no abre la app")
        }
    }

    func test3_Notificacion() {
        app.launch()
        app.buttons["Ajustes"].tap()
        let picker = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Cómo te avisa'")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        sleep(1)
        shot("12-elegir-modo")
        app.buttons["Notificación"].tap()
        allow("notificaciones")
        sleep(2)
        button("Probar dentro de 10").tap()
        sleep(1)
        shot("13-modo-notificacion")
        XCUIDevice.shared.press(.home)
        let banner = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Prueba: Ir a comprar'")).firstMatch
        let rang = banner.waitForExistence(timeout: 25)
        shot("14-notificacion")
        print("NOTIFICACION: \(rang)")
        XCTAssertTrue(rang, "No llega la notificación")
    }

    func test4_Borrar() {
        app.launch()
        let row = element("Ir a comprar")
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.swipeLeft()
        app.buttons["Borrar"].firstMatch.tap()
        XCTAssertTrue(element("Graba tu primer aviso").waitForExistence(timeout: 5), "No se borra")
        shot("15-borrado")
    }
}
