package modelo;

public enum RolOperador {
    RECEPCIONISTA("Recepción"), MOZO("Mozo"), COCINA("Cocina"),
    CAJERO("Caja"), ADMINISTRADOR("Administración");

    private final String puesto;

    RolOperador(String puesto) {
        this.puesto = puesto;
    }

    public String puesto() {
        return puesto;
    }
}
