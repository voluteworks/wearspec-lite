# WearSpec Lite v1.0

Universal mechanical, thermal, and hydraulic realism extension for BeamNG.drive by VoluteWorks.

WearSpec Lite is a standalone Vehicle Lua extension built from scratch. It requires zero JBeam modifications, overwrites no base game files, and stays dormant on AI traffic vehicles.

## Features (EN)
- **Turbocharger Thermal Inertia (C):** Realistic cartridge heat buildup under sustained boost. Hot shutdowns above 520 C without idling cause oil coking and progressive power loss.
- **Cold and Overheated Oil Physics:** Heavy load below 55 C oil temperature accelerates internal wear. Overheated oil above 122 C lowers idle oil pressure and risks bearing seizure above 136 C.
- **Money-Shift Protection:** Over-revving beyond 107% of redline causes mechanical damage; exceeding 122% results in engine seizure.
- **Low-RPM Lugging Knock:** Full throttle in high gear at low RPM under boost or high coolant temperature triggers knock ignition cut.
- **Hydraulic Brake Boiling:** Heavy braking heats caliper fluid past boiling (~205 C), causing vapor lock and a flashing brake warning light. Pumping the brake pedal temporarily restores hydraulic pressure.
- **Starter, Clutch, and Vacuum Reserve:** Continuous cranking heats the starter motor; slipping a manual clutch overheats the disc; shutting off the engine while moving depletes vacuum assist after a few presses.
- **Smart Vehicle Detection:** Automatically adapts to automatic transmissions, turbocharged engines, and electric vehicles.

## Возможности (RU)
- **Инерционная тепловая модель турбины (C):** картридж прогревается постепенно под наддувом. Глушение раскалённой турбины (выше 520 C) без остывания на холостых приводит к закоксовке масла и потере тяги.
- **Физика холодного и перегретого масла:** высокие обороты и буст на холодном масле (ниже 55 C) ускоряют износ, а перегрев выше 122 C снижает давление на холостых и выше 136 C грозит проворотом вкладышей.
- **Последствия перекрута (money-shift):** раскрутка выше 107% от отсечки наносит урон двигателю, выше 122% приводит к клину.
- **Детонация внатяг:** газ в пол на низких оборотах и высокой передаче под нагрузкой вызывает детонацию с откатом зажигания.
- **Закипание тормозной жидкости:** затяжные торможения доводят жидкость до кипения (~205 C) с падением усилия и миганием лампы (!). Быстрая прокачка педалью временно возвращает давление.
- **Стартер, сцепление и вакуумник:** тепловая защита стартера, перегрев сцепления на МКПП и расход запаса вакуума при заглушенном двигателе.
- **Автоопределение типа авто:** корректно отличает АКПП от МКПП, турбомоторы и электромобили.

## Download & Installation

**Official BeamNG.drive Repository (recommended):**
Subscribe directly in-game via the Repository (search for `WearSpec Lite`) or grab it here:
[WearSpec Lite on BeamNG.com](https://www.beamng.com/resources/wearspec-lite.40540/)

**Manual installation (GitHub Releases):**
Download the latest `.zip` archive from the Releases tab and drop it into your BeamNG `mods` folder without unpacking.

## WearSpec Pro & Community
An expanded **WearSpec Pro** edition — adding persistent per-vehicle mileage and wear saving (JSON), a Mystery Used Car generator, per-wheel brake customization, electrical failures, and a live OBD-II fault scanner — is **coming soon**.
- Join the VoluteWorks Discord for release updates, previews, and support: https://discord.gg/Qcx7RrPN8Z

## Legal Notice / Правовая информация
Copyright (c) 2026 VoluteWorks. All Rights Reserved. See [LICENSE](LICENSE) for full terms.

Compatibility is tested against the current BeamNG.drive release as of publication. WearSpec is an independent, user-created modification and is not affiliated with, endorsed by, or sponsored by BeamNG GmbH. BeamNG.drive is a registered trademark of BeamNG GmbH.
