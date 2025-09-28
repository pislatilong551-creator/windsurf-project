document.addEventListener('DOMContentLoaded', function() {
    // Get the button in the hero section
    const heroButton = document.querySelector('.hero button');
    
    // Add click event listener
    if (heroButton) {
        heroButton.addEventListener('click', function() {
            alert('Welcome to the Windsurf Project! We\'re excited to have you join us.');
        });
    }
    
    // Add smooth scrolling for navigation links
    const navLinks = document.querySelectorAll('nav a');
    navLinks.forEach(link => {
        link.addEventListener('click', function(e) {
            e.preventDefault();
            // In a real application, this would scroll to the appropriate section
            console.log('Navigation to:', this.textContent);
        });
    });
});