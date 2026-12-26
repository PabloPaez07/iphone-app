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

    private func allow(_ name: String, timeout: TimeInterval = 30) {
        let end = Date().addingTimeInterval(timeout)
        while Date() < end {
            for label in ["Allow", "Permitir", "OK"] {
                let button = springboard.buttons.matching(identifier: label).firstMatch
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
        allow("microfono", timeout: 12)
        let stop = app.buttons["Terminar de grabar"]
        XCTAssertTrue(stop.waitForExistence(timeout: 20), "No aparece la pantalla de grabar")
        sleep(3)
        shot("02-grabando")
        stop.tap()

        let name = app.textFields["Nombre (opcional)"]
        XCTAssertTrue(name.waitForExistence(timeout: 20), "No aparece el formulario")
        shot("03-formulario")
        name.tap()
        name.typeText("Ir a comprar\n")
        app.buttons["En 1 hora"].tap()
        sleep(1)
        shot("04-hora")
        let day = app.datePickers.firstMatch
        print("PERMISO selectores de fecha: \(app.datePickers.count), \(day.exists)")
        button("Programar").tap()
        allow("alarmas")
        allow("notificaciones", timeout: 3)
        XCTAssertTrue(element("Ir a comprar").waitForExistence(timeout: 10), "El aviso no sale en la lista")
        sleep(1)
        shot("05-lista")
        XCTAssertFalse(element("Tus avisos no van a sonar").exists, "Dice que no tiene permiso")

        // Editar
        element("Ir a comprar").tap()
        XCTAssertTrue(button("Guardar").waitForExistence(timeout: 20), "No se abre para editar")
        app.buttons["Mañana 14:00"].tap()
        sleep(1)
        shot("06-editar")
        button("Guardar").tap()
        XCTAssertTrue(element("Mañana").waitForExistence(timeout: 20), "No cambia de día")
        sleep(1)
        shot("07-lista-manana")

        // Se conserva al cerrar
        app.terminate()
        app.launch()
        XCTAssertTrue(element("Ir a comprar").waitForExistence(timeout: 10), "Se pierde al cerrar la app")
    }

    private func openSettings() {
        app.launch()
        let settings = app.buttons["Ajustes"]
        XCTAssertTrue(settings.waitForExistence(timeout: 30))
        settings.tap()
        XCTAssertTrue(button("Probar dentro de 10").waitForExistence(timeout: 20))
        sleep(2)
    }

    func test2_AlarmaConElMovilDesbloqueado() {
        openSettings()
        shot("08-ajustes")
        button("Probar dentro de 10").tap()
        sleep(1)
        shot("09-prueba-programada")
        XCUIDevice.shared.press(.home)
        let listen = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Escuchar'")).firstMatch
        let rang = listen.waitForExistence(timeout: 90)
        print("ALARMA desbloqueado: \(rang)")
        sleep(4)
        shot("10-alarma-desbloqueado")
        XCTAssertTrue(rang, "No salta la alarma")
        guard rang else { return }
        listen.tap()
        let opened = app.wait(for: .runningForeground, timeout: 40)
        print("ESCUCHAR abre la app: \(opened)")
        shot("11-escuchar")
        XCTAssertTrue(opened, "Escuchar no abre la app")
    }

    func test3_AlarmaConElMovilBloqueado() {
        openSettings()
        button("Probar dentro de 10").tap()
        sleep(1)
        XCUIDevice.shared.perform(NSSelectorFromString("pressLockButton"))
        let title = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Prueba: Ir a comprar'")).firstMatch
        let rang = title.waitForExistence(timeout: 90)
        print("ALARMA bloqueado: \(rang)")
        sleep(5)
        shot("12-alarma-bloqueado")
        XCTAssertTrue(rang, "No salta la alarma con el móvil bloqueado")
        for label in ["Stop", "Parar", "Detener"] where springboard.buttons[label].exists {
            springboard.buttons[label].firstMatch.tap()
            print("ALARMA parada con \(label)")
            break
        }
        sleep(2)
        XCUIDevice.shared.press(.home)
    }

    func test4_Notificacion() {
        openSettings()
        let picker = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Cómo te avisa'")).firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        picker.tap()
        sleep(2)
        shot("13-elegir-modo")
        app.buttons["Notificación"].firstMatch.tap()
        allow("notificaciones", timeout: 15)
        sleep(3)
        button("Probar dentro de 10").tap()
        sleep(1)
        shot("14-modo-notificacion")
        XCUIDevice.shared.press(.home)
        let banner = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Prueba: Ir a comprar'")).firstMatch
        let rang = banner.waitForExistence(timeout: 60)
        print("NOTIFICACION: \(rang)")
        shot("15-notificacion")
        XCTAssertTrue(rang, "No llega la notificación")
    }

    func test5_Borrar() {
        app.launch()
        let row = element("Ir a comprar")
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        row.swipeLeft()
        app.buttons["Borrar"].firstMatch.tap()
        XCTAssertTrue(element("Graba tu primer aviso").waitForExistence(timeout: 15), "No se borra")
        shot("16-borrado")
    }

    /// Se toca «Escuchar» en la alarma con la app cerrada. Con el tono normal, porque el simulador
    /// de iOS 26 se cierra al reproducir sonidos propios.
    func test6_EscucharEnLaAlarma() {
        app.launchArguments += ["-PRUEBA", "normal-boton"]
        app.launch()
        XCTAssertTrue(element("Ir a comprar").waitForExistence(timeout: 30))
        sleep(4)
        app.terminate()
        let listen = springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Escuchar'")).firstMatch
        let rang = listen.waitForExistence(timeout: 90)
        print("ALARMA con la app cerrada: \(rang)")
        sleep(3)
        shot("20-alarma-app-cerrada")
        XCTAssertTrue(rang)
        guard rang else { return }
        listen.tap()
        let opened = app.wait(for: .runningForeground, timeout: 60)
        sleep(2)
        shot("21-tras-escuchar")
        print("ESCUCHAR abre la app: \(opened), reproduciendo: \(app.buttons["Parar"].exists)")
        XCTAssertTrue(opened)
    }

    func test7_TocarLaNotificacion() {
        openSettings()
        button("Probar dentro de 10").tap()
        sleep(2)
        app.terminate()
        let banner = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Prueba: Ir a comprar'")).firstMatch
        let rang = banner.waitForExistence(timeout: 90)
        print("NOTIFICACION con la app cerrada: \(rang)")
        XCTAssertTrue(rang)
        guard rang else { return }
        banner.tap()
        let opened = app.wait(for: .runningForeground, timeout: 60)
        sleep(2)
        shot("22-tras-tocar-notificacion")
        print("NOTIFICACION abre la app: \(opened), reproduciendo: \(app.buttons["Parar"].exists)")
        XCTAssertTrue(opened)
    }
}
