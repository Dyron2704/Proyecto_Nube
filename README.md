# # Proyecto 1 · Librería Tinta en AWS

**Autor:** Dayron Lucero  
**Entorno:** AWS Academy Learner Lab  
**Región:** US East (N. Virginia), `us-east-1`

Desplegué la web estática de Librería Tinta con Nginx en Amazon EC2. En el nivel medio añadí un segundo servidor y configuré un nombre DNS privado con pesos 80/20. En el nivel avanzado automaticé la creación del grupo de seguridad y el lanzamiento de una instancia con AWS CLI.

## Arquitectura

```mermaid
flowchart TD
    INTERNET["Internet"] --> IGW["libreria-igw"]

    subgraph VPC["libreria-vpc · 10.0.0.0/16"]
        IGW --- RT["libreria-rt-publica · 0.0.0.0/0 → libreria-igw"]
        RT --- SUB["libreria-publica · 10.0.1.0/24 · us-east-1a"]
        SUB --- EC1["libreria-web · 10.0.1.4"]
        SUB --- EC2["libreria-web-2 · 10.0.1.136"]
        SG["libreria-web-sg"] -.- EC1
        SG -.- EC2
        SUB --- CLI["libreria-web-cli"]
        SGCLI["libreria-web-cli-sg"] -.- CLI
    end

    DNS["Route 53 · zona privada libreria.lab"] -.->|Asociada a| VPC
    DNS -->|Peso 80| EC1
    DNS -->|Peso 20| EC2
```

La subred `libreria-publica` es pública porque su tabla de rutas dirige `0.0.0.0/0` a la puerta de enlace de Internet. Las instancias tienen una IPv4 pública para servir la web por HTTP.

## Nivel básico

Creé la VPC, la subred, la puerta de enlace de Internet y la tabla de rutas desde la consola de AWS. Lancé `libreria-web` con Amazon Linux 2023, tipo `t3.micro`, clave `vockey` y un volumen EBS `gp3` de 8 GiB, 3000 IOPS y 125 MB/s, sin instantáneas. La instancia lleva las etiquetas `Proyecto=P1` y `Alumno=Dayron Lucero`.

El grupo `libreria-web-sg` permite **HTTP (TCP 80)** desde `0.0.0.0/0` para que cualquiera pueda consultar la web. La regla de **SSH directo (TCP 22)** limita la administración a una sola IPv4 mediante `/32`. Durante las pruebas añadí una regla SSH específica para la lista de prefijos de EC2 Instance Connect.

El script [`user-data1.sh`](scripts/user-data1.sh) instala Nginx al arrancar la instancia y publica la página con la dirección, el horario y una recomendación de lectura. El pie de página muestra el autor, el nombre interno del servidor y la fecha del despliegue.

### Presupuesto básico

La estimación supone que el servidor funciona todo el mes en `us-east-1`.

| Concepto | Coste mensual |
|---|---:|
| EC2 y volumen EBS | 8,23 USD |
| Una IPv4 pública en uso | 3,65 USD |
| **Total** | **11,88 USD** |

[Estimación en AWS Pricing Calculator](https://calculator.aws/#/estimate?id=4755c486c4df6c4a1c8933a77727ad684581babe)

Para reducir el coste de cómputo, se puede detener la instancia cuando no se utilice. El volumen EBS sigue generando coste mientras se conserve.

### Capturas del nivel básico

- [VPC `libreria-vpc`](img/vpc.png)
- [Subred pública `libreria-publica`](img/subred-publica.png)
- [Puerta de enlace `libreria-igw`](img/gateway-internet.png)
- [Tabla de rutas `libreria-rt-publica`](img/tabla-rutas.png)
- [Reglas de entrada de `libreria-web-sg`](img/grupo-seguridad.png)
- [Detalles de la instancia `libreria-web`](img/ec2-servidor-1.png)
- [Web del Servidor 1 con la IP pública visible](img/web-servidor-1.png)

## Nivel medio · DNS privado

Lancé `libreria-web-2` en la misma VPC, subred y grupo de seguridad. Usé [`user-data2.sh`](scripts/user-data2.sh) para que su página mostrara el texto **Servidor 2**.

Creé la zona alojada privada `libreria.lab` en Route 53 y la asocié a `libreria-vpc`. Configuré dos registros A para `web.libreria.lab`, ambos con política ponderada y TTL de 60 segundos.

| ID del registro | IPv4 privada | Peso |
|---|---|---:|
| `libreria-web` | `10.0.1.4` | 80 |
| `libreria-web-2` | `10.0.1.136` | 20 |

Desde una terminal de `libreria-web`, dentro de la VPC, comprobé la resolución del nombre y realicé varias peticiones HTTP:

```bash
getent ahostsv4 web.libreria.lab
curl -i --connect-timeout 5 http://web.libreria.lab/
curl -fsS --connect-timeout 5 http://web.libreria.lab/ | grep -E 'Servidor 2|ec2\.internal'
```

En una prueba, el nombre resolvió a `10.0.1.4` y Nginx devolvió `200 OK` con la página del Servidor 1. En otra petición al mismo nombre apareció **Servidor 2** y el hostname `ip-10-0-1-136.ec2.internal`. Los pesos 80/20 son los configurados en Route 53. Estas pruebas muestran que el mismo nombre llega a ambos servidores.

### Presupuesto del nivel medio

**Pendiente:** completar la estimación mensual en AWS Pricing Calculator con las dos instancias EC2 encendidas todo el mes, sus volúmenes EBS, dos IPv4 públicas y la zona privada de Route 53. Añadir aquí el total y el enlace compartido.

### Capturas del nivel medio

- [Detalles de la instancia `libreria-web-2`](img/ec2-servidor-2.png)
- [Web del Servidor 2 con la IP pública visible](img/web-servidor-2.png)
- [Registros ponderados 80/20 en Route 53](img/route53-80-20.png)
- [Respuesta del Servidor 1 mediante `web.libreria.lab`](img/dns-servidor-1.png)
- [Respuesta del Servidor 2 mediante `web.libreria.lab`](img/dns-servidor-2.png)

## Nivel avanzado · Despliegue con AWS CLI

Completé [`desplegar.sh`](scripts/desplegar.sh) y lo ejecuté en AWS CloudShell con [`user-data1.sh`](scripts/user-data1.sh) en la misma carpeta. El script reutiliza la VPC y la subred del nivel básico, consulta la AMI de Amazon Linux 2023, crea `libreria-web-cli-sg` con las reglas de HTTP y SSH y lanza la instancia `libreria-web-cli`.

```bash
bash -n desplegar.sh && bash -n user-data1.sh
bash desplegar.sh
```

El script esperó a que la instancia estuviera en ejecución, consultó su IPv4 pública e imprimió `http://100.55.14.92`. Abrí esa URL en el navegador y comprobé que cargaba la página de Librería Tinta.

- [Ejecución de `desplegar.sh` en CloudShell](img/despliegue-cli.png)
- [Web desplegada mediante AWS CLI](img/web-cli.png)

## Uso de IA

He usado ChatGPT plus para que me guie a hacer el proyecto paso a paso y para la creacion del readme para mas facilidad

Dos consultas que me resultaron útiles:

- «¿Dónde tengo que poner ese comando?» para encontrar la terminal de la instancia y probar el DNS desde la VPC.
- «Explícamelo para hacerlo yo» para entender cómo el script de CloudShell crea los recursos y cómo EC2 ejecuta los datos de usuario.

Una indicación inicial de ChatGPT fue usar «Lanzar más como esta» mientras `libreria-web` estaba detenida. La consola mostró que la instancia de origen debía estar en ejecución. Inicié `libreria-web`, repetí la operación y pude preparar el segundo servidor.

Al ejecutar el script en CloudShell obtuve el error `invalid option name set: pipefail`, aunque `bash -n` había pasado. Convertí los saltos de línea de `desplegar.sh` y `user-data1.sh` de CRLF a LF y volví a ejecutar el despliegue correctamente.
