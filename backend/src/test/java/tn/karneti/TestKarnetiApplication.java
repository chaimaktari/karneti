package tn.karneti;

import org.springframework.boot.SpringApplication;

public class TestKarnetiApplication {

	public static void main(String[] args) {
		SpringApplication.from(KarnetiApplication::main).with(TestcontainersConfiguration.class).run(args);
	}

}
