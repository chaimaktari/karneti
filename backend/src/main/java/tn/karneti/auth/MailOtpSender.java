package tn.karneti.auth;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

/** Email delivery (Mailpit in dev). No SMS provider in V1: phone resets are not sent. */
@Component
public class MailOtpSender implements OtpSender {

    private final ObjectProvider<JavaMailSender> mail;

    public MailOtpSender(ObjectProvider<JavaMailSender> mail) {
        this.mail = mail;
    }

    @Override
    public boolean send(String login, String code) {
        JavaMailSender sender = mail.getIfAvailable();
        if (sender == null || LoginNormalizer.isPhone(login)) return false;
        var msg = new SimpleMailMessage();
        msg.setFrom("no-reply@karneti.local");
        msg.setTo(login);
        msg.setSubject("Karneti : code de vérification / رمز التحقق");
        msg.setText("Votre code Karneti : " + code + "\nIl expire dans 10 minutes.\n\nرمز كرنتي: " + code);
        sender.send(msg);
        return true;
    }
}
