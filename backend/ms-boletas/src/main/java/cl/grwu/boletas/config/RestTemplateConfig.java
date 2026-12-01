package cl.grwu.boletas.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.web.client.RestTemplate;

@Configuration
public class RestTemplateConfig {

    @Bean
    public RestTemplate restTemplate() {
        // JdkClientHttpRequestFactory usa java.net.http.HttpClient (JDK 11+), que si soporta PATCH.
        // El factory por defecto (HttpURLConnection) lanza "Invalid HTTP method: PATCH" y
        // impide descontar stock en ms-catalogo. No requiere dependencias nuevas.
        return new RestTemplate(new JdkClientHttpRequestFactory());
    }
}
