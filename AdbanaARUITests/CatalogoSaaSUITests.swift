import XCTest

/// Requiere el backend local con un restaurante publicado (slug en ADBANA_E2E_SLUG). Se omite si no está configurado.
final class CatalogoSaaSUITests: XCTestCase {
    func testRestauranteDelSaaSApareceYAbreSuCarta() throws {
        let env = ProcessInfo.processInfo.environment
        guard let slug = env["ADBANA_E2E_SLUG"] else { throw XCTSkip("Define ADBANA_E2E_SLUG para la prueba de punta a punta.") }
        let carpeta = env["ADBANA_E2E_CAPTURAS"]
        let app = XCUIApplication()
        app.launch()
        func captura(_ nombre: String) {
            guard let carpeta else { return }
            try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: carpeta).appendingPathComponent(nombre + ".png"))
        }
        app.buttons["rubro-pollerias"].tap()
        let tarjeta = app.buttons["restaurante-\(slug)"]
        var intentos = 0
        while !tarjeta.isHittable && intentos < 6 { app.swipeUp(); intentos += 1 }
        XCTAssertTrue(tarjeta.waitForExistence(timeout: 10))
        captura("1-inicio-pollerias")
        tarjeta.tap()
        XCTAssertTrue(app.staticTexts["1/4 de pollo a la brasa"].waitForExistence(timeout: 15))
        captura("2-carta")
    }
}
