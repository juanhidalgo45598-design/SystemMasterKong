package modelo;

public record Opcion(Object id,String label) {
    @Override public String toString() {return label;}
}
